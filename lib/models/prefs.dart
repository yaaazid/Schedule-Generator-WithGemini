enum Peak {
  morning('Pagi', 9 * 60 + 30),
  noon('Siang', 14 * 60),
  night('Malam', 20 * 60);

  const Peak(this.label, this.at);
  final String label;

  /// Menit ketika pikiran paling segar.
  final int at;
}

class WorkPrefs {
  const WorkPrefs({
    this.start = 8 * 60,
    this.end = 17 * 60,
    this.breakStart = 12 * 60,
    this.breakMinutes = 60,
    this.peak = Peak.morning,
    this.days = const {1, 2, 3, 4, 5},
    this.notes = '',
  });

  final int start, end, breakStart, breakMinutes;
  final Peak peak;

  /// Hari kerja, 1 untuk Senin sampai 7 untuk Minggu.
  final Set<int> days;
  final String notes;

  WorkPrefs copyWith({
    int? start,
    int? end,
    int? breakStart,
    int? breakMinutes,
    Peak? peak,
    Set<int>? days,
    String? notes,
  }) => WorkPrefs(
    start: start ?? this.start,
    end: end ?? this.end,
    breakStart: breakStart ?? this.breakStart,
    breakMinutes: breakMinutes ?? this.breakMinutes,
    peak: peak ?? this.peak,
    days: days ?? this.days,
    notes: notes ?? this.notes,
  );

  static String _t(int m) => '${'${m ~/ 60}'.padLeft(2, '0')}:${'${m % 60}'.padLeft(2, '0')}';

  static int _m(Object? s, int or) {
    final p = '$s'.split(':');
    final h = int.tryParse(p[0]), m = p.length > 1 ? int.tryParse(p[1]) : 0;
    return h == null || m == null ? or : h * 60 + m;
  }

  /// Nama kolomnya sama dengan versi lama.
  Map<String, dynamic> toJson() => {
    'workStartTime': _t(start),
    'workEndTime': _t(end),
    'breakStartTime': _t(breakStart),
    'breakDurationMinutes': breakMinutes,
    'additionalNotes': notes,
    'peak': peak.name,
    'days': days.toList()..sort(),
  };

  factory WorkPrefs.fromJson(Map<String, dynamic> j) => WorkPrefs(
    start: _m(j['workStartTime'], 480),
    end: _m(j['workEndTime'], 1020),
    breakStart: _m(j['breakStartTime'], 720),
    breakMinutes: (j['breakDurationMinutes'] as num?)?.toInt() ?? 60,
    notes: j['additionalNotes'] as String? ?? '',
    peak: Peak.values.asNameMap()[j['peak']] ?? Peak.morning,
    days: {...?(j['days'] as List?)?.cast<int>()}.isEmpty
        ? const {1, 2, 3, 4, 5}
        : {...(j['days'] as List).cast<int>()},
  );
}
