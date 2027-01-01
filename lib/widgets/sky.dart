import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Warna langit sepanjang hari: menit sejak tengah malam dan warnanya.
const _sky = [
  (0, Color(0xFF0B1033)), (250, Color(0xFF151B4B)), (300, Color(0xFF37357A)), (340, Color(0xFFA85C8C)), //
  (372, Color(0xFFF39A7B)), (415, Color(0xFFFCD3A1)), (475, Color(0xFFC4E4F6)), (600, Color(0xFF84C8F4)),
  (760, Color(0xFF55AAEB)), (900, Color(0xFF7CC0F0)), (985, Color(0xFFF7DDA8)), (1045, Color(0xFFF9A66C)),
  (1088, Color(0xFFD9627A)), (1130, Color(0xFF673F8C)), (1185, Color(0xFF23235F)), (1440, Color(0xFF0B1033)),
];

Color skyAt(num m) {
  final t = m.clamp(0, 1440).toDouble();
  for (var i = 1; i < _sky.length; i++) {
    final (b, cb) = _sky[i];
    final (a, ca) = _sky[i - 1];
    if (t <= b) return Color.lerp(ca, cb, (t - a) / (b - a))!;
  }
  return _sky.last.$2;
}

/// Tulisan di atas langit: putih saat gelap, tinta saat terang.
Color inkAt(num m) => skyAt(m).computeLuminance() > .36 ? const Color(0xFF14204A) : Colors.white;

LinearGradient skyGradient(int from, int to, {Axis axis = Axis.vertical}) {
  final at = [
    from,
    for (final (m, _) in _sky)
      if (m > from && m < to) m,
    to,
  ];
  return LinearGradient(
    begin: axis == Axis.vertical ? Alignment.topCenter : Alignment.centerLeft,
    end: axis == Axis.vertical ? Alignment.bottomCenter : Alignment.centerRight,
    colors: [for (final m in at) skyAt(m)],
    stops: [for (final m in at) (m - from) / (to - from)],
  );
}

/// Satu hari penuh sebagai langit yang tinggi: subuh di atas, malam di bawah.
/// Bintang dan awannya ditempatkan sekali, lalu bergeser sedikit mengikuti guliran.
class DaySky extends StatelessWidget {
  const DaySky({super.key, required this.from, required this.to, required this.scroll});
  final int from, to;
  final ScrollController scroll;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      DecoratedBox(decoration: BoxDecoration(gradient: skyGradient(from, to))),
      for (final (depth, seed) in const [(.05, 3), (.13, 8)])
        AnimatedBuilder(
          animation: scroll,
          builder: (_, child) =>
              Transform.translate(offset: Offset(0, scroll.hasClients ? scroll.offset * depth : 0), child: child),
          child: RepaintBoundary(child: CustomPaint(painter: _SkyThings(from, to, seed))),
        ),
    ],
  );
}

class _SkyThings extends CustomPainter {
  const _SkyThings(this.from, this.to, this.seed);
  final int from, to, seed;

  @override
  void paint(Canvas canvas, Size s) {
    final r = Random(seed), span = to - from;
    double y(num m) => (m - from) / span * s.height;
    for (var i = 0; i < 150; i++) {
      final m = from + r.nextDouble() * span, x = r.nextDouble() * s.width, k = r.nextDouble();
      final dark = 1 - (skyAt(m).computeLuminance() / .1).clamp(0.0, 1.0);
      if (dark <= 0) continue;
      canvas.drawCircle(
        Offset(x, y(m)),
        .5 + k * k * 1.5,
        Paint()..color = Colors.white.withValues(alpha: dark * (.25 + k * .7)),
      );
    }
    for (var i = 0; i < 11; i++) {
      final m = 430 + (i + r.nextDouble()) * 56;
      if (m > 1080) break;
      final w = 110 + r.nextDouble() * 190, warm = m > 930 || m < 470;
      cloud(
        canvas,
        Offset(r.nextDouble() * s.width, y(m)),
        w,
        warm ? const Color(0xFFFFE9D2) : Colors.white,
        .34 + r.nextDouble() * .3,
        r,
      );
    }
  }

  /// Awan digambar sekali jadi gambar kecil, lalu ditempel. Menggambarnya langsung berarti satu lapisan
  /// sebesar layar dengan blur untuk tiap awan, dan itu membuat tab peramban kehabisan tenaga.
  static final _awan = <(int, Color), ui.Image>{};
  static const _lebar = 320.0;

  static ui.Image _cetak(int jenis, Color c) => _awan.putIfAbsent((jenis, c), () {
    final rec = ui.PictureRecorder(), canvas = Canvas(rec), r = Random(jenis * 31 + 5);
    const w = 260.0, o = Offset(_lebar / 2, 110);
    final p = Paint()..maskFilter = const MaskFilter.blur(BlurStyle.normal, w * .035);
    for (var i = 0; i < 9; i++) {
      final t = i / 8, h = sin(t * pi) * w * .2 * (.7 + r.nextDouble() * .6);
      final at = o + Offset((t - .5) * w, -h * .55);
      p.shader = RadialGradient(
        center: const Alignment(-.3, -.6),
        colors: [c, Color.lerp(c, const Color(0xFFB9CBEA), .55)!],
      ).createShader(Rect.fromCircle(center: at, radius: h + w * .06));
      canvas.drawCircle(at, h * .75 + w * .045, p);
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromCenter(center: o, width: w * 1.05, height: w * .1), const Radius.circular(w)),
      Paint()
        ..color = Color.lerp(c, const Color(0xFFB9CBEA), .35)!
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, w * .035),
    );
    final pic = rec.endRecording(), img = pic.toImageSync(_lebar.toInt(), 150);
    pic.dispose();
    return img;
  });

  static void cloud(Canvas canvas, Offset o, double w, Color c, double a, Random r) {
    final k = w / 260;
    canvas.drawImageRect(
      _cetak(r.nextInt(5), c),
      const Rect.fromLTWH(0, 0, _lebar, 150),
      Rect.fromLTWH(o.dx - _lebar / 2 * k, o.dy - 110 * k, _lebar * k, 150 * k),
      Paint()
        ..color = Colors.white.withValues(alpha: a)
        ..filterQuality = FilterQuality.medium,
    );
  }

  @override
  bool shouldRepaint(_SkyThings old) => old.from != from || old.to != to;
}

/// Latar di belakang panel: potongan langit di sekitar jam sekarang, dengan matahari atau bulan.
class NowSky extends StatelessWidget {
  const NowSky({super.key, required this.minute, this.orb = true});
  final int minute;
  final bool orb;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            // atasnya diambil dari jam yang lebih siang, supaya birunya tetap jernih saat fajar dan senja
            skyAt(
              minute < 720 ? min(720, minute + (minute > 330 ? 120 : 0)) : max(720, minute - (minute < 1110 ? 120 : 0)),
            ),
            skyAt(minute),
            Color.lerp(skyAt(minute), const Color(0xFFFFE6C7), minute > 330 && minute < 1110 ? .5 : .1)!,
          ],
        ),
      ),
      child: CustomPaint(painter: _NowThings(minute, orb), size: Size.infinite),
    ),
  );
}

class _NowThings extends CustomPainter {
  const _NowThings(this.minute, this.orb);
  final int minute;
  final bool orb;

  @override
  void paint(Canvas canvas, Size s) {
    final r = Random(5), dark = 1 - (skyAt(minute).computeLuminance() / .1).clamp(0.0, 1.0);
    for (var i = 0; i < 160 && dark > 0; i++) {
      final k = r.nextDouble();
      canvas.drawCircle(
        Offset(r.nextDouble() * s.width, r.nextDouble() * s.height),
        .5 + k * k * 1.5,
        Paint()..color = Colors.white.withValues(alpha: dark * (.2 + k * .7)),
      );
    }
    final day = minute >= 345 && minute <= 1095, t = day ? (minute - 345) / 750 : ((minute + 345) % 1440) / 690;
    final o = Offset(s.width * (.12 + .76 * t), s.height * (.62 - .46 * sin(t * pi)));
    if (orb) paintOrb(canvas, o, min(s.width, s.height) * .055, day);
    if (day) {
      for (var i = 0; i < 4; i++) {
        _SkyThings.cloud(
          canvas,
          Offset(s.width * (.1 + i * .28 + r.nextDouble() * .1), s.height * (.12 + r.nextDouble() * .6)),
          150 + r.nextDouble() * 170,
          Colors.white,
          .5,
          r,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_NowThings old) => old.minute != minute;
}

void paintOrb(Canvas canvas, Offset o, double r, bool sun) {
  final glow = sun ? const Color(0xFFFFE3A3) : const Color(0xFFC9D6FF);
  canvas.drawCircle(
    o,
    r * 4.4,
    Paint()
      ..shader = RadialGradient(
        colors: [glow.withValues(alpha: .6), glow.withValues(alpha: .16), glow.withValues(alpha: 0)],
        stops: const [0, .42, 1],
      ).createShader(Rect.fromCircle(center: o, radius: r * 4.4)),
  );
  canvas.drawCircle(
    o,
    r,
    Paint()
      ..shader = RadialGradient(
        center: const Alignment(-.35, -.4),
        colors: sun
            ? const [Color(0xFFFFFDF2), Color(0xFFFFD873), Color(0xFFFFB648)]
            : const [Color(0xFFFFFFFF), Color(0xFFE1E8FF), Color(0xFFA9B7E8)],
      ).createShader(Rect.fromCircle(center: o, radius: r)),
  );
  if (!sun) {
    for (final (x, y, q) in const [(-.25, .3, .2), (.35, -.1, .15), (.1, .55, .12), (-.05, -.45, .13)]) {
      canvas.drawCircle(o + Offset(x * r, y * r), q * r, Paint()..color = const Color(0x338090C8));
    }
  }
}
