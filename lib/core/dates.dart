const dayNames = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'];
const monthNames = [
  'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni', //
  'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
];

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Tambah hari lewat kalender, supaya tetap benar di hari pergantian jam.
DateTime addDays(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);

String dateKey(DateTime d) => '${d.year}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}';

/// Menit sejak tengah malam jadi "09.30".
String clock(int m) => '${'${m ~/ 60 % 24}'.padLeft(2, '0')}.${'${m % 60}'.padLeft(2, '0')}';

String span(int minutes) {
  final h = minutes ~/ 60, m = minutes % 60;
  return [if (h > 0) '$h jam', if (m > 0 || h == 0) '$m menit'].join(' ');
}

/// Lama yang ringkas untuk kolom sempit: "2,5 jam" atau "45 mnt".
String clockSpan(int m) =>
    m < 60 ? '$m mnt' : '${(m / 60).toStringAsFixed(m % 60 == 0 ? 0 : 1).replaceAll('.', ',')} jam';

String shortDate(DateTime d) => '${d.day} ${monthNames[d.month - 1].substring(0, 3)}';
String longDate(DateTime d) => '${dayNames[d.weekday - 1]}, ${d.day} ${monthNames[d.month - 1]}';

String relativeDay(DateTime d, DateTime now) => switch (dateOnly(d).difference(dateOnly(now)).inHours) {
  > -13 && < 13 => 'Hari ini',
  >= 13 && < 37 => 'Besok',
  _ => '${dayNames[d.weekday - 1]}, ${shortDate(d)}',
};

/// Untuk di tengah kalimat: "hari ini", "besok", tapi nama hari tetap berhuruf besar.
String inlineDay(DateTime d, DateTime now) {
  final s = relativeDay(d, now);
  return s.contains(',') ? s : s.toLowerCase();
}
