import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:myschedule/services/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final now = DateTime(2026, 12, 28, 7);
  Future<AppState> start() async => AppState(await SharedPreferences.getInstance(), clock: () => now);

  test('tugas dan pengaturan dari versi lama terbaca', () async {
    SharedPreferences.setMockInitialValues({
      'tasks': jsonEncode([
        {
          'id': 'a', 'name': 'Revisi', 'durationMinutes': 90, 'priority': 'high', 'category': 'work', //
          'deadline': null, 'notes': null, 'isCompleted': false, 'createdAt': '2026-04-16T10:00:00.000',
        },
      ]),
      'work_preferences': jsonEncode({
        'workStartTime': '09:30', 'workEndTime': '18:00', 'breakStartTime': '12:00', //
        'breakDurationMinutes': 30, 'additionalNotes': null,
      }),
    });
    final s = await start();
    expect(s.tasks.single.name, 'Revisi');
    expect(s.prefs.start, 570);
    expect(s.prefs.notes, '');
  });

  test('jadwal tetap ada setelah aplikasi dibuka lagi, dan centangnya tidak tertukar', () async {
    SharedPreferences.setMockInitialValues({});
    final s = await start();
    s.addAll(['revisi laporan 60 menit penting', 'belajar flutter 60 menit', 'cuci baju 30 menit']);
    await s.generate([s.day]);
    final third = s.blocks(s.day).where((b) => b.isTask).toList()[2];
    s.toggleBlock(s.day, third);
    final again = await start();
    final bs = again.blocks(again.day).where((b) => b.isTask).toList();
    expect(bs.length, 3);
    expect([for (final b in bs) b.done], [false, false, true]);
    expect(again.task(third.taskId)!.done, isTrue);
  });

  test('susun ulang tidak menggandakan, dan bisa dibatalkan', () async {
    SharedPreferences.setMockInitialValues({});
    final s = await start();
    s.addAll(['a 60 menit', 'b 120 menit', 'c 45 menit']);
    final week = s.weekFrom(now).where((d) => d.weekday < 6).toList();
    await s.generate(week);
    await s.generate([s.day]);
    await s.generate(week);
    int total() => week.expand(s.blocks).where((b) => b.isTask).fold(0, (n, b) => n + b.minutes);
    expect(total(), 225);
    s.remove(s.tasks.first);
    expect(total(), 165);
    s.undo();
    expect(total(), 225);
    expect(s.tasks.length, 3);
  });

  test('kunci lama yang ditolak tetap menghasilkan jadwal', () async {
    SharedPreferences.setMockInitialValues({'api_key': 'x'});
    final s = await start();
    s.addAll(['a 60 menit']);
    // di lingkungan tes semua permintaan internet dijawab 400
    await s.generate([s.day]);
    expect(s.notice, contains('disusun tanpa AI'));
    expect(s.blocks(s.day).where((b) => b.isTask).length, 1);
  });

  test('janji besok masuk ke harinya sendiri, bukan dianggap tidak muat', () async {
    SharedPreferences.setMockInitialValues({});
    final s = await start();
    s.addAll(['rapat 45 menit besok jam 10', 'email 30 menit']);
    await s.generate([s.day]);
    expect(s.leftovers, isEmpty);
    final b = s.blocks(DateTime(2026, 12, 29)).single;
    expect((b.start, b.end, b.locked), (600, 645, true));
    await s.generate([s.day]);
    expect(s.blocks(DateTime(2026, 12, 29)).length, 1);
  });
}
