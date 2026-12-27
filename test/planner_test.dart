import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:myschedule/core/dates.dart';
import 'package:myschedule/models/block.dart';
import 'package:myschedule/models/prefs.dart';
import 'package:myschedule/models/task.dart';
import 'package:myschedule/services/planner.dart';

final monday = DateTime(2026, 12, 28), dawn = DateTime(2026, 12, 28, 6);

Task task(
  String n,
  int m, {
  Priority p = Priority.medium,
  TaskCategory c = TaskCategory.work,
  DateTime? due,
  DateTime? at,
}) => Task(id: n, name: n, minutes: m, priority: p, category: c, deadline: due, fixedAt: at, createdAt: dawn);

void check(List<Block> bs, WorkPrefs p) {
  for (var i = 0; i < bs.length; i++) {
    expect(bs[i].minutes, greaterThan(0));
    for (var j = i + 1; j < bs.length; j++) {
      expect(bs[i].overlaps(bs[j]), isFalse, reason: '${bs[i].title} ${bs[i].start} ${bs[j].title} ${bs[j].start}');
    }
  }
}

void main() {
  test('tugas fokus prioritas tinggi masuk pagi, olahraga di ujung hari', () {
    final r = Planner(const WorkPrefs(), now: dawn).plan(
      [monday],
      {
        task('Olahraga', 45, c: TaskCategory.health, p: Priority.low): 45,
        task('Email', 30, p: Priority.low): 30,
        task('Laporan', 80, p: Priority.high): 80,
      },
    );
    final b = r.days[monday]!;
    check(b, const WorkPrefs());
    expect(b.first.title, 'Laporan');
    expect(b.last.title, 'Olahraga');
    expect(r.leftovers, isEmpty);
    expect(b.where((x) => x.kind == BlockKind.rest).single.start, 720);
  });

  test('tugas panjang dipecah dan total menitnya tetap', () {
    final r = Planner(const WorkPrefs(), now: dawn).plan([monday], {task('Skripsi', 200): 200});
    final b = r.days[monday]!.where((x) => x.isTask).toList();
    expect(b.length, 3);
    expect(b.fold(0, (n, x) => n + x.minutes), 200);
    expect(b.first.title, 'Skripsi (1/3)');
  });

  test('hari ini tidak menaruh tugas di jam yang sudah lewat', () {
    final r = Planner(const WorkPrefs(), now: DateTime(2026, 12, 28, 14, 7)).plan([monday], {task('A', 60): 60});
    expect(r.days[monday]!.single.start, 14 * 60 + 10);
  });

  test('yang tidak muat dilaporkan, bukan dihilangkan', () {
    final t = {for (var i = 0; i < 12; i++) task('T$i', 90): 90};
    final r = Planner(const WorkPrefs(), now: dawn).plan([monday], t);
    final placed = r.days[monday]!.where((x) => x.isTask).fold(0, (n, x) => n + x.minutes);
    expect(placed + r.leftovers.values.fold(0, (a, b) => a + b), 12 * 90);
    expect(r.leftovers, isNotEmpty);
  });

  test('mingguan membagi beban dan menghormati tenggat', () {
    final days = [for (var i = 0; i < 5; i++) addDays(monday, i)];
    final due = task('Tenggat Selasa', 120, due: DateTime(2026, 12, 29, 23, 59));
    final r = Planner(
      const WorkPrefs(),
      now: dawn,
    ).plan(days, {due: 120, for (var i = 0; i < 8; i++) task('T$i', 90): 90});
    expect(r.leftovers, isEmpty);
    for (final d in days) {
      check(r.days[d]!, const WorkPrefs());
      expect(r.days[d]!.where((b) => b.taskId == due.id).isNotEmpty && d.isAfter(addDays(monday, 1)), isFalse);
    }
    final load = [for (final d in days) r.days[d]!.where((b) => b.isTask).fold(0, (n, b) => n + b.minutes)];
    expect(load.reduce(max) - load.reduce(min), lessThanOrEqualTo(150), reason: '$load');
  });

  test('blok terkunci dan jam tetap tidak dipindah', () {
    const keep = Block(id: 'k', title: 'Kunci', start: 540, end: 600, locked: true);
    final r = Planner(const WorkPrefs(), now: dawn).plan(
      [monday],
      {task('Rapat', 60, at: DateTime(2026, 12, 28, 10)): 60, task('A', 60): 60},
      kept: {
        monday: [keep],
      },
    );
    final b = r.days[monday]!;
    check(b, const WorkPrefs());
    expect(b.firstWhere((x) => x.id == 'k').start, 540);
    expect(b.firstWhere((x) => x.title == 'Rapat').start, 600);
  });

  test('acak: tidak pernah bertabrakan, tidak ada menit yang hilang', () {
    final r = Random(7);
    for (var n = 0; n < 300; n++) {
      final p = WorkPrefs(
        start: 300 + r.nextInt(40) * 10,
        end: 900 + r.nextInt(50) * 10,
        breakStart: 660 + r.nextInt(12) * 10,
        breakMinutes: r.nextInt(4) * 30,
        peak: Peak.values[r.nextInt(3)],
      );
      final t = {
        for (var i = 0; i < 1 + r.nextInt(14); i++)
          task('T$i', 5 * (1 + r.nextInt(50)), p: Priority.values[r.nextInt(3)], c: TaskCategory.values[r.nextInt(6)]):
              0,
      };
      final need = {for (final k in t.keys) k: k.minutes};
      final days = [for (var i = 0; i < 1 + r.nextInt(6); i++) addDays(monday, i)];
      final out = Planner(p, now: DateTime(2026, 12, 28, r.nextInt(20), r.nextInt(60))).plan(days, need);
      var total = out.leftovers.values.fold(0, (a, b) => a + b);
      for (final d in days) {
        check(out.days[d]!, p);
        total += out.days[d]!.where((b) => b.isTask).fold(0, (a, b) => a + b.minutes);
      }
      expect(total, need.values.fold(0, (a, b) => a + b));
    }
  });

  test('menggeser blok mendorong yang tertabrak, bukan yang dikunci', () {
    const a = Block(id: 'a', title: 'a', start: 500, end: 560),
        b = Block(id: 'b', title: 'b', start: 480, end: 540),
        c = Block(id: 'c', title: 'c', start: 565, end: 600, locked: true);
    final r = Planner.settle([a, b, c], first: 'a');
    check(r, const WorkPrefs());
    expect(r.firstWhere((x) => x.id == 'a').start, 500);
    expect(r.firstWhere((x) => x.id == 'c').start, 565);
    expect(r.firstWhere((x) => x.id == 'b').start, 600);
  });
}
