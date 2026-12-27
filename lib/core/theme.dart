import 'package:flutter/material.dart';

import '../models/task.dart';

class Palette extends ThemeExtension<Palette> {
  const Palette(this.paper, this.card, this.ink, this.soft, this.line, this.accent, this.onAccent, this.warn);

  final Color paper, card, ink, soft, line, accent, onAccent, warn;

  static const light = Palette(
    Color(0xFFF7F9FD),
    Color(0xFFFFFFFF),
    Color(0xFF161B33),
    Color(0xFF565D7A),
    Color(0x1A161B33), //
    Color(0xFF2B4BDB),
    Color(0xFFFFFFFF),
    Color(0xFFB3401F),
  );
  static const dark = Palette(
    Color(0xFF12152B),
    Color(0xFF1C2140),
    Color(0xFFF1F3FC),
    Color(0xFFA9B0D0),
    Color(0x26F1F3FC), //
    Color(0xFFA9BAFF),
    Color(0xFF12152B),
    Color(0xFFFFB08F),
  );

  @override
  Palette copyWith() => this;

  @override
  Palette lerp(Palette? o, double t) {
    if (o == null) return this;
    Color m(Color a, Color b) => Color.lerp(a, b, t)!;
    return Palette(
      m(paper, o.paper),
      m(card, o.card),
      m(ink, o.ink),
      m(soft, o.soft),
      m(line, o.line), //
      m(accent, o.accent),
      m(onAccent, o.onAccent),
      m(warn, o.warn),
    );
  }
}

extension PaletteOf on BuildContext {
  Palette get c => Theme.of(this).extension<Palette>()!;
  bool get calm => MediaQuery.of(this).disableAnimations;
}

TextStyle ui(double size, {double w = 450, Color? color, double? h, double ls = 0}) => TextStyle(
  fontFamily: 'Figtree',
  fontSize: size,
  color: color,
  height: h,
  letterSpacing: ls,
  fontVariations: [FontVariation('wght', w)],
);

/// Dua warna tiap kategori: atas dan bawah kartunya. Cukup gelap untuk tulisan putih.
(Color, Color) hue(TaskCategory c) => switch (c) {
  TaskCategory.work => (const Color(0xFF3B63F0), const Color(0xFF2442B8)),
  TaskCategory.meeting => (const Color(0xFF0F8A9D), const Color(0xFF0A6173)),
  TaskCategory.study => (const Color(0xFF8A4FE0), const Color(0xFF6430B0)),
  TaskCategory.personal => (const Color(0xFFD6467F), const Color(0xFFA62A5E)),
  TaskCategory.health => (const Color(0xFF17865A), const Color(0xFF0C6240)),
  TaskCategory.other => (const Color(0xFFB65A14), const Color(0xFF8A400A)),
};

IconData icon(TaskCategory c) => switch (c) {
  TaskCategory.work => Icons.work_rounded,
  TaskCategory.meeting => Icons.groups_rounded,
  TaskCategory.study => Icons.menu_book_rounded,
  TaskCategory.personal => Icons.home_rounded,
  TaskCategory.health => Icons.directions_run_rounded,
  TaskCategory.other => Icons.push_pin_rounded,
};

ThemeData buildTheme(Brightness b) {
  final p = b == Brightness.dark ? Palette.dark : Palette.light;
  return ThemeData(
    brightness: b,
    fontFamily: 'Figtree',
    scaffoldBackgroundColor: p.paper,
    colorScheme: ColorScheme.fromSeed(
      seedColor: const Color(0xFF2B4BDB),
      brightness: b,
    ).copyWith(surface: p.paper, primary: p.accent, onPrimary: p.onAccent, onSurface: p.ink),
    splashFactory: InkSparkle.splashFactory,
    extensions: [p],
    tooltipTheme: TooltipThemeData(textStyle: ui(13, color: p.paper, w: 550)),
  );
}
