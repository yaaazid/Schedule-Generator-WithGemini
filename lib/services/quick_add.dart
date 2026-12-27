import '../core/dates.dart';
import '../models/task.dart';

/// Membaca satu kalimat biasa jadi tugas, misalnya "revisi laporan 90 menit besok jam 10 penting".
class QuickAdd {
  const QuickAdd(this.name, this.minutes, this.priority, this.category, this.deadline, this.fixedAt);

  final String name;
  final int? minutes;
  final Priority? priority;
  final TaskCategory category;
  final DateTime? deadline, fixedAt;

  Task toTask(String id, DateTime now) => Task(
    id: id,
    name: name,
    minutes: minutes ?? 45,
    priority: priority ?? Priority.medium,
    category: category,
    deadline: deadline,
    fixedAt: fixedAt,
    createdAt: now,
  );

  static const _words = {
    TaskCategory.meeting: ['rapat', 'meeting', 'zoom', 'telepon', 'ketemu', 'wawancara', 'interview', 'presentasi'],
    TaskCategory.study: [
      'belajar',
      'kuliah',
      'baca',
      'ujian',
      'skripsi',
      'kursus',
      'pr',
      'sekolah',
      'latihan',
      'hafalan',
    ],
    TaskCategory.health: [
      'olahraga',
      'lari',
      'gym',
      'dokter',
      'renang',
      'futsal',
      'badminton',
      'jalan',
      'sepeda',
      'obat',
    ],
    TaskCategory.personal: [
      'belanja',
      'cuci',
      'bersih',
      'beres',
      'keluarga',
      'masak',
      'jemput',
      'bayar',
      'servis',
      'rumah',
    ],
    TaskCategory.work: [
      'laporan', 'kerja', 'email', 'desain', 'coding', 'revisi', 'klien', 'proposal', 'website', 'web', //
      'bug', 'deploy', 'invoice', 'proyek', 'project', 'magang', 'kantor',
    ],
  };

  static TaskCategory guess(String s) {
    final w = s.toLowerCase().split(RegExp(r'[^a-z]+')).toSet();
    for (final e in _words.entries) {
      if (e.value.any(w.contains)) return e.key;
    }
    return TaskCategory.other;
  }

  static QuickAdd? parse(String text, DateTime now) {
    var s = ' ${text.trim()} ';
    if (s.trim().isEmpty) return null;
    Match? take(String re) {
      final m = RegExp(re, caseSensitive: false).firstMatch(s);
      if (m != null) s = s.replaceRange(m.start, m.end, ' ');
      return m;
    }

    // lama pengerjaan: angka di depan "jam" atau "menit"
    int? minutes;
    if (take(r'\s(setengah|½)\s+jam(?=[\s,.])') != null) {
      minutes = 30;
    } else {
      final h = take(r'\s(\d+(?:[.,]\d+)?)\s*jam(?:\s+(setengah))?(?:\s+(\d+)\s*(?:menit|mnt|m))?(?=[\s,.])');
      if (h != null) {
        minutes =
            (double.parse(h[1]!.replaceAll(',', '.')) * 60).round() + (h[2] != null ? 30 : int.parse(h[3] ?? '0'));
      } else {
        final m = take(r'\s(\d+)\s*(?:menit|mnt|min|m)(?=[\s,.])');
        if (m != null) minutes = int.parse(m[1]!);
      }
    }

    // jam mulai: angka di belakang "jam" atau "pukul"
    int? at;
    final t = take(r'\s(?:jam|pukul|pkl)\.?\s*(\d{1,2})(?:[.:](\d{2}))?(?:\s*(pagi|siang|sore|malam))?(?=[\s,.])');
    if (t != null) {
      var h = int.parse(t[1]!);
      final part = t[3]?.toLowerCase();
      if ((part == 'sore' || part == 'malam') && h < 12) h += 12;
      if (part == 'siang' && h < 7) h += 12;
      if (h < 24) at = h * 60 + int.parse(t[2] ?? '0');
    }

    // hari, dengan atau tanpa kata tenggat
    const due = r'(?:(sebelum|deadline|tenggat|paling lambat|maks(?:imal)?)\s+)?';
    DateTime? day;
    var isDue = false;
    final today = dateOnly(now);
    final a = take(
      '\\s$due(?:hari\\s+)?(hari ini|nanti|besok|lusa|senin|selasa|rabu|kamis|jum[\'’]?at|sabtu|minggu|ahad)(?:\\s+(depan))?(?=[\\s,.])',
    );
    if (a != null) {
      isDue = a[1] != null;
      final w = a[2]!.toLowerCase().replaceAll(RegExp("['’]"), '');
      const names = ['senin', 'selasa', 'rabu', 'kamis', 'jumat', 'sabtu', 'minggu'];
      day = switch (w) {
        'hari ini' || 'nanti' => today,
        'besok' => addDays(today, 1),
        'lusa' => addDays(today, 2),
        _ => () {
          final i = w == 'ahad' ? 7 : names.indexOf(w) + 1;
          var n = (i - today.weekday) % 7;
          if (n == 0) n = 7;
          if (a[3] != null && n < 7 && i > today.weekday) n += 7;
          return addDays(today, n);
        }(),
      };
    } else {
      final b = take(
        '\\s$due(?:tanggal|tgl)?\\s*(\\d{1,2})\\s+(jan|feb|mar|apr|mei|jun|jul|agu|sep|okt|nov|des)[a-z]*(?=[\\s,.])',
      );
      if (b != null) {
        isDue = b[1] != null;
        final m = monthNames.indexWhere((n) => n.toLowerCase().startsWith(b[3]!.toLowerCase())) + 1;
        day = DateTime(now.year, m, int.parse(b[2]!));
        if (day.isBefore(today)) day = DateTime(now.year + 1, m, int.parse(b[2]!));
      }
    }

    Priority? p;
    if (take(r'\s(?:(?:sangat\s+)?penting|urgent|mendesak|prioritas\s+tinggi|!+)(?=[\s,.])') != null) p = Priority.high;
    if (p == null && take(r'\s(?:santai|kalau sempat|nggak buru-buru|prioritas\s+rendah)(?=[\s,.])') != null) {
      p = Priority.low;
    }

    final name = s
        .replaceAll(RegExp(r'\s+(selama|di|pada|untuk|dan|sampai)\s*$', caseSensitive: false), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAll(RegExp(r'^[\s,.]+|[\s,.]+$'), '');
    if (name.isEmpty) return null;

    DateTime? deadline, fixed;
    if (at != null && !isDue) {
      day ??= at > now.hour * 60 + now.minute ? today : addDays(today, 1);
      fixed = DateTime(day.year, day.month, day.day, at ~/ 60, at % 60);
    } else if (day != null) {
      deadline = at == null
          ? DateTime(day.year, day.month, day.day, 23, 59)
          : DateTime(day.year, day.month, day.day, at ~/ 60, at % 60);
    }
    return QuickAdd(name[0].toUpperCase() + name.substring(1), minutes, p, guess(name), deadline, fixed);
  }
}
