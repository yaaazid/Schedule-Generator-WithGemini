import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../core/dates.dart';
import '../models/block.dart';
import '../models/task.dart';
import 'planner.dart';

class GeminiException implements Exception {
  const GeminiException(this.message);
  final String message;
}

/// Gemini memilih urutan dan alasannya. Hasilnya selalu diperiksa: yang bertabrakan, di luar jam kerja,
/// atau terlewat dibetulkan oleh [Planner], jadi tugas tidak bisa hilang karena jawaban AI yang keliru.
class Gemini {
  Gemini(this.apiKey, {http.Client? client}) : _client = client ?? http.Client();

  final String apiKey;
  final http.Client _client;

  /// Alias yang diarahkan Google ke model Flash terbaru.
  static const model = 'gemini-flash-latest';
  static final _url = Uri.https('generativelanguage.googleapis.com', '/v1beta/models/$model:generateContent');

  static const _schema = {
    'type': 'OBJECT',
    'properties': {
      'ringkasan': {'type': 'STRING'},
      'blok': {
        'type': 'ARRAY',
        'items': {
          'type': 'OBJECT',
          'properties': {
            'tanggal': {'type': 'STRING'},
            'tugas': {'type': 'INTEGER'},
            'mulai': {'type': 'STRING'},
            'menit': {'type': 'INTEGER'},
            'alasan': {'type': 'STRING'},
          },
          'required': ['tanggal', 'tugas', 'mulai', 'menit', 'alasan'],
        },
      },
    },
    'required': ['ringkasan', 'blok'],
  };

  Future<(PlanResult, String)> plan(
    Planner planner,
    List<DateTime> days,
    Map<Task, int> tasks,
    Map<DateTime, List<Block>> kept,
  ) async {
    final list = tasks.keys.toList(), p = planner.prefs;
    String d(DateTime t) => '${dateKey(t)} ${clock(t.hour * 60 + t.minute)}';
    final prompt = [
      'Susun jadwal untuk hari berikut: ${days.map((e) => '${dateKey(e)} (${dayNames[e.weekday - 1]})').join(', ')}.',
      'Sekarang ${d(planner.now)}. Jangan menaruh apa pun sebelum itu.',
      'Jam kerja ${clock(p.start)} sampai ${clock(p.end)}. '
          'Istirahat ${clock(p.breakStart)} selama ${p.breakMinutes} menit, jangan diisi.',
      'Paling segar: ${p.peak.label.toLowerCase()}, sekitar ${clock(p.peak.at)}.',
      if (p.notes.trim().isNotEmpty) 'Catatan pengguna: ${p.notes.trim()}',
      'Tugas, nomornya dipakai di kolom "tugas":',
      for (final (i, t) in list.indexed)
        '$i. ${t.name}; ${tasks[t]} menit; prioritas ${t.priority.label.toLowerCase()}; ${t.category.label.toLowerCase()}'
            '${t.deadline == null ? '' : '; tenggat ${d(t.deadline!)}'}'
            '${t.fixedAt == null ? '' : '; jam tetap ${d(t.fixedAt!)}'}'
            '${(t.notes ?? '').isEmpty ? '' : '; catatan: ${t.notes}'}',
      if (kept.values.any((b) => b.isNotEmpty)) 'Waktu yang sudah terpakai:',
      for (final e in kept.entries)
        for (final b in e.value) '- ${dateKey(e.key)} ${clock(b.start)} sampai ${clock(b.end)}',
      'Aturan: yang mendesak dan penting didahulukan, yang butuh fokus di jam segar, satu blok paling lama 90 menit '
          '(tugas panjang dipecah jadi beberapa blok), beri jeda 10 menit antar blok, total menit tiap tugas harus pas.',
      '"mulai" ditulis HH:MM. "alasan" satu kalimat pendek berbahasa Indonesia, tanpa menyebut nomor tugas. '
          '"ringkasan" satu atau dua kalimat pendek.',
    ].join('\n');

    final Map<String, dynamic> body;
    try {
      body = await _ask(prompt);
    } on TimeoutException {
      throw const GeminiException('Gemini terlalu lama menjawab');
    } on http.ClientException {
      throw const GeminiException('Gemini tidak bisa dihubungi, cek internet');
    } on FormatException {
      throw const GeminiException('Jawaban Gemini tidak terbaca');
    }
    return (_check(planner, days, tasks, kept, list, body), body['ringkasan'] as String? ?? '');
  }

  Future<Map<String, dynamic>> _ask(String prompt) async {
    for (var i = 0; ; i++) {
      final r = await _client
          .post(
            _url,
            // kunci dikirim lewat header supaya tidak ikut tercatat di alamat
            headers: {'content-type': 'application/json', 'x-goog-api-key': apiKey},
            body: jsonEncode({
              'contents': [
                {
                  'role': 'user',
                  'parts': [
                    {'text': prompt},
                  ],
                },
              ],
              'generationConfig': {
                'temperature': .4,
                'responseMimeType': 'application/json',
                'responseSchema': _schema,
              },
            }),
          )
          .timeout(const Duration(seconds: 45));
      if (r.statusCode == 200) {
        final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
        final parts = ((j['candidates'] as List?)?.firstOrNull as Map?)?['content']?['parts'] as List?;
        final text = [
          for (final p in parts ?? const [])
            if (p['thought'] != true) p['text'] ?? '',
        ].join();
        final out = jsonDecode(text);
        if (out is Map<String, dynamic> && out['blok'] is List) return out;
        throw const FormatException();
      }
      if (i < 2 && (r.statusCode == 429 || r.statusCode >= 500)) {
        await Future<void>.delayed(Duration(seconds: 2 << i));
        continue;
      }
      throw GeminiException(switch (r.statusCode) {
        400 || 401 || 403 => 'Kunci Gemini ditolak, cek lagi di Pengaturan',
        404 => 'Model Gemini tidak ditemukan',
        429 => 'Jatah Gemini sedang habis, coba lagi nanti',
        _ => 'Gemini sedang bermasalah (${r.statusCode})',
      });
    }
  }

  PlanResult _check(
    Planner planner,
    List<DateTime> days,
    Map<Task, int> tasks,
    Map<DateTime, List<Block>> kept,
    List<Task> list,
    Map<String, dynamic> body,
  ) {
    final need = {...tasks}, p = planner.prefs, n = planner.now;
    final byKey = {for (final d in days) dateKey(d): d},
        good = {
          for (final d in days) d: <Block>[...?kept[d]],
        };
    final count = <String, int>{};
    for (final raw in body['blok'] as List) {
      if (raw is! Map) continue;
      final day = byKey[raw['tanggal']], i = (raw['tugas'] as num?)?.toInt(), m = (raw['menit'] as num?)?.toInt();
      final at = RegExp(r'^(\d{1,2})[:.](\d{2})').firstMatch('${raw['mulai']}');
      if (day == null || i == null || i < 0 || i >= list.length || m == null || m < 5 || at == null) continue;
      final t = list[i], start = int.parse(at[1]!) * 60 + int.parse(at[2]!), minutes = m > need[t]! ? need[t]! : m;
      // jam tetap selalu diurus Planner
      if (t.fixedAt != null || minutes <= 0) continue;
      final id = '${n.microsecondsSinceEpoch}-g${count.values.fold(0, (a, b) => a + b)}';
      final b = Block(
        id: id,
        taskId: t.id,
        title: t.name,
        start: start,
        end: start + minutes,
        reason: '${raw['alasan'] ?? ''}'.trim(),
      );
      final early = dateKey(day) == dateKey(n) && start < n.hour * 60 + n.minute;
      final inBreak = start < p.breakStart + p.breakMinutes && p.breakStart < b.end;
      final fixed = list.any(
        (o) =>
            o.fixedAt != null &&
            dateKey(o.fixedAt!) == dateKey(day) &&
            start < o.fixedAt!.hour * 60 + o.fixedAt!.minute + tasks[o]! &&
            o.fixedAt!.hour * 60 + o.fixedAt!.minute < b.end,
      );
      if (early || inBreak || fixed || start < p.start || b.end > p.end || good[day]!.any(b.overlaps)) continue;
      good[day]!.add(b);
      need[t] = need[t]! - minutes;
      count.update(t.id, (v) => v + 1, ifAbsent: () => 1);
    }
    // sisanya, kalau ada, disusun dengan aturan biasa di sela yang masih kosong
    return planner.plan(days, {
      for (final e in need.entries)
        if (e.value > 0) e.key: e.value,
    }, kept: good);
  }
}
