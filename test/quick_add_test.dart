import 'package:flutter_test/flutter_test.dart';
import 'package:myschedule/models/task.dart';
import 'package:myschedule/services/quick_add.dart';

void main() {
  // Minggu, 27 Desember 2026, 09.00
  final now = DateTime(2026, 12, 27, 9);
  QuickAdd p(String s) => QuickAdd.parse(s, now)!;

  test('kalimat lengkap', () {
    final q = p('revisi laporan 90 menit besok jam 10 penting');
    expect(q.name, 'Revisi laporan');
    expect(q.minutes, 90);
    expect(q.fixedAt, DateTime(2026, 12, 28, 10));
    expect(q.priority, Priority.high);
    expect(q.category, TaskCategory.work);
    expect(q.deadline, isNull);
  });

  test('"2 jam" itu lama, "jam 2 siang" itu waktu', () {
    final q = p('belajar flutter 2 jam hari ini jam 2 siang');
    expect(q.name, 'Belajar flutter');
    expect(q.minutes, 120);
    expect(q.fixedAt, DateTime(2026, 12, 27, 14));
  });

  test('lama dalam berbagai tulisan', () {
    expect(p('a 1,5 jam').minutes, 90);
    expect(p('a 1 jam 15 menit').minutes, 75);
    expect(p('a setengah jam').minutes, 30);
    expect(p('a 45m').minutes, 45);
    expect(p('a 1 jam setengah').minutes, 90);
    expect(p('baca buku').minutes, isNull);
  });

  test('tenggat', () {
    expect(p('kirim invoice sebelum jumat').deadline, DateTime(2027, 1, 1, 23, 59));
    expect(p('bayar listrik besok').deadline, DateTime(2026, 12, 28, 23, 59));
    expect(p('proposal deadline 30 desember jam 17.00').deadline, DateTime(2026, 12, 30, 17));
    expect(p('proposal deadline 30 desember').name, 'Proposal');
  });

  test('nama tanpa keterangan tetap utuh', () {
    final q = p('Minta tanda tangan pak RT');
    expect(q.name, 'Minta tanda tangan pak RT');
    expect(q.deadline ?? q.fixedAt ?? q.minutes, isNull);
    expect(QuickAdd.parse('   ', now), isNull);
    expect(QuickAdd.parse('30 menit', now), isNull);
  });
}
