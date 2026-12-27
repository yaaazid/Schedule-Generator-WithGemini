import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:myschedule/models/prefs.dart';
import 'package:myschedule/models/task.dart';
import 'package:myschedule/services/gemini.dart';
import 'package:myschedule/services/planner.dart';

void main() {
  final day = DateTime(2026, 12, 28), planner = Planner(const WorkPrefs(), now: DateTime(2026, 12, 28, 6));
  Task t(String n, int m) => Task(id: n, name: n, minutes: m, createdAt: day);

  http.Response reply(Object o) => http.Response(
    jsonEncode({
      'candidates': [
        {
          'content': {
            'parts': [
              {'text': jsonEncode(o)},
            ],
          },
        },
      ],
    }),
    200,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );

  test('jawaban yang keliru dibetulkan, tidak ada menit yang hilang', () async {
    final a = t('A', 60), b = t('B', 60), c = t('C', 60);
    late http.Request sent;
    final g = Gemini(
      'rahasia',
      client: MockClient((r) async {
        sent = r;
        return reply({
          'ringkasan': 'Mulai pelan.',
          'blok': [
            {'tanggal': '2026-12-28', 'tugas': 0, 'mulai': '09:00', 'menit': 60, 'alasan': 'Segar'},
            // bertabrakan dengan yang pertama
            {'tanggal': '2026-12-28', 'tugas': 1, 'mulai': '09:30', 'menit': 60, 'alasan': 'x'},
            // tugas yang tidak ada, jam istirahat, dan jam 3 pagi
            {'tanggal': '2026-12-28', 'tugas': 9, 'mulai': '10:00', 'menit': 60, 'alasan': 'x'},
            {'tanggal': '2026-12-28', 'tugas': 2, 'mulai': '12:15', 'menit': 60, 'alasan': 'x'},
            {'tanggal': '2026-12-28', 'tugas': 2, 'mulai': '03:00', 'menit': 60, 'alasan': 'x'},
          ],
        });
      }),
    );
    final (r, text) = await g.plan(planner, [day], {a: 60, b: 60, c: 60}, {});
    final bs = r.days[day]!.where((x) => x.isTask).toList();
    expect(text, 'Mulai pelan.');
    expect(bs.firstWhere((x) => x.taskId == 'A').start, 540);
    expect(bs.map((x) => x.taskId).toSet(), {'A', 'B', 'C'});
    expect(bs.fold(0, (n, x) => n + x.minutes), 180);
    for (final x in bs) {
      for (final y in bs) {
        if (x != y) expect(x.overlaps(y), isFalse);
      }
    }
    expect(sent.url.toString(), isNot(contains('rahasia')));
    expect(sent.headers['x-goog-api-key'], 'rahasia');
  });

  test('kunci salah dan jawaban rusak jadi pesan yang jelas', () async {
    Future<String> fail(http.Response r) async {
      try {
        await Gemini('x', client: MockClient((_) async => r)).plan(planner, [day], {t('A', 30): 30}, {});
        return 'tidak gagal';
      } on GeminiException catch (e) {
        return e.message;
      }
    }

    expect(await fail(http.Response('{}', 403)), contains('Kunci Gemini ditolak'));
    expect(await fail(http.Response('bukan json', 200)), contains('tidak terbaca'));
    expect(await fail(reply({'lain': 1})), contains('tidak terbaca'));
  });
}
