import 'dart:math';
import 'dart:ui';

import 'package:flutter/material.dart';

import '../core/theme.dart';

/// Permukaan kaca: latar diburamkan dan dijenuhkan, tepinya menangkap cahaya dari kiri atas.
class Glass extends StatelessWidget {
  const Glass({super.key, required this.child, this.radius = 28, this.padding, this.tint, this.blur = 20});

  final Widget child;
  final double radius, blur;
  final EdgeInsetsGeometry? padding;
  final Color? tint;

  static const _vivid = ColorFilter.matrix([
    1.34, -.25, -.09, 0, 0, //
    -.11, 1.2, -.09, 0, 0,
    -.11, -.25, 1.36, 0, 0,
    0, 0, 0, 1, 0,
  ]);

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      boxShadow: const [BoxShadow(color: Color(0x2B0A1033), blurRadius: 34, offset: Offset(0, 14))],
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.compose(
          outer: _vivid,
          inner: ImageFilter.blur(sigmaX: blur, sigmaY: blur, tileMode: TileMode.mirror),
        ),
        child: CustomPaint(
          foregroundPainter: _Rim(radius),
          child: ColoredBox(
            color: tint ?? const Color(0x59101A3E),
            child: Padding(padding: padding ?? EdgeInsets.zero, child: child),
          ),
        ),
      ),
    ),
  );
}

class _Rim extends CustomPainter {
  const _Rim(this.radius);
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size, rr = RRect.fromRectAndRadius(r.deflate(.7), Radius.circular(radius));
    canvas.drawRRect(
      rr,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..shader = const SweepGradient(
          transform: GradientRotation(-pi * .75),
          colors: [
            Color(0xE6FFFFFF), Color(0x33FFFFFF), Color(0x1AFFFFFF), Color(0x99FFFFFF), //
            Color(0x26FFFFFF), Color(0x33FFFFFF), Color(0xE6FFFFFF),
          ],
          stops: [0, .16, .36, .5, .66, .84, 1],
        ).createShader(r),
    );
    canvas.drawRRect(
      rr,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x2EFFFFFF), Color(0x00FFFFFF), Color(0x00FFFFFF), Color(0x14FFFFFF)],
          stops: [0, .3, .75, 1],
        ).createShader(r),
    );
  }

  @override
  bool shouldRepaint(_Rim old) => old.radius != radius;
}

/// Tombol yang memantul sedikit saat ditekan.
class Bouncy extends StatefulWidget {
  const Bouncy({super.key, required this.child, required this.onTap, this.label, this.radius = 99});

  final Widget child;
  final VoidCallback? onTap;
  final String? label;
  final double radius;

  @override
  State<Bouncy> createState() => _BouncyState();
}

class _BouncyState extends State<Bouncy> {
  bool _down = false, _over = false;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: widget.label,
    child: AnimatedScale(
      scale: context.calm ? 1 : (_down ? .94 : (_over ? 1.025 : 1)),
      duration: Duration(milliseconds: _down ? 90 : 420),
      curve: _down ? Curves.easeOut : Curves.elasticOut,
      child: Material(
        type: MaterialType.transparency,
        borderRadius: BorderRadius.circular(widget.radius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onTap,
          onHighlightChanged: (v) => setState(() => _down = v),
          onHover: (v) => setState(() => _over = v),
          child: widget.child,
        ),
      ),
    ),
  );
}

/// Pilihan bergeser dengan penanda yang meluncur.
class Segmented<T> extends StatelessWidget {
  const Segmented({super.key, required this.items, required this.value, required this.onChanged});

  final Map<T, String> items;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.c, keys = items.keys.toList(), i = keys.indexOf(value), n = keys.length;
    return Container(
      height: 48,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: c.line, borderRadius: BorderRadius.circular(99)),
      child: Stack(
        children: [
          AnimatedAlign(
            duration: Duration(milliseconds: context.calm ? 0 : 420),
            curve: const Cubic(.3, 1.35, .45, 1),
            alignment: Alignment(n == 1 ? 0 : -1 + 2 * i / (n - 1), 0),
            child: FractionallySizedBox(
              widthFactor: 1 / n,
              heightFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF353D6B) : c.card,
                  borderRadius: BorderRadius.circular(99),
                  boxShadow: const [BoxShadow(color: Color(0x24000000), blurRadius: 10, offset: Offset(0, 3))],
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (final k in keys)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: k == value,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onChanged(k),
                      child: Center(
                        child: Text(
                          items[k]!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: ui(14.5, w: 640, color: k == value ? c.ink : c.soft),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
