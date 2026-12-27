import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../core/scope.dart';
import '../core/theme.dart';
import '../models/block.dart';
import '../widgets/glass.dart';
import '../widgets/sky.dart';

class FocusRoute extends PageRouteBuilder<void> {
  FocusRoute(DateTime day, Block b)
    : super(
        transitionDuration: const Duration(milliseconds: 500),
        pageBuilder: (_, _, _) => FocusScreen(day, b),
        transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
      );
}

/// Satu tugas, satu layar. Lingkarannya habis bersama waktunya.
class FocusScreen extends StatefulWidget {
  const FocusScreen(this.day, this.block, {super.key});
  final DateTime day;
  final Block block;

  @override
  State<FocusScreen> createState() => _FocusScreenState();
}

class _FocusScreenState extends State<FocusScreen> {
  late final Duration _total = Duration(minutes: widget.block.minutes);
  late Duration _left = _total;
  // dihitung dari jam, bukan dari jumlah detak, supaya tetap tepat walau layarnya sempat tertidur
  DateTime? _until;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _run();
  }

  void _run() {
    _until = DateTime.now().add(_left);
    _t = Timer.periodic(const Duration(milliseconds: 250), (_) {
      final d = _until!.difference(DateTime.now());
      setState(() => _left = d.isNegative ? Duration.zero : d);
      if (_left == Duration.zero) _pause();
    });
    setState(() {});
  }

  void _pause() {
    _t?.cancel();
    setState(() => _until = null);
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app, b = widget.block, n = app.now, m = n.hour * 60 + n.minute, ink = inkAt(m);
    final size = min(MediaQuery.sizeOf(context).shortestSide * .74, 380.0), end = _left == Duration.zero;
    final s = _left.inSeconds, time = '${'${s ~/ 60}'.padLeft(2, '0')}.${'${s % 60}'.padLeft(2, '0')}';
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          NowSky(minute: m),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    Text(
                      b.title,
                      textAlign: TextAlign.center,
                      style: ui(28, w: 720, color: ink, ls: -.7, h: 1.15),
                    ),
                    const SizedBox(height: 26),
                    Glass(
                      radius: size,
                      tint: const Color(0x80141B44),
                      child: SizedBox.square(
                        dimension: size,
                        child: CustomPaint(
                          painter: _Ring(_left.inMilliseconds / _total.inMilliseconds),
                          child: Center(
                            child: Text(
                              end ? 'Selesai' : time,
                              style: ui(
                                end ? size * .15 : size * .23,
                                w: 700,
                                color: Colors.white,
                                ls: -2,
                              ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 28),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _round(Icons.close_rounded, 'Tutup', () => Navigator.pop(context)),
                        const SizedBox(width: 14),
                        _round(
                          end
                              ? Icons.replay_rounded
                              : (_until == null ? Icons.play_arrow_rounded : Icons.pause_rounded),
                          end ? 'Ulangi' : (_until == null ? 'Lanjut' : 'Jeda'),
                          () {
                            if (end) _left = _total;
                            _until == null ? _run() : _pause();
                          },
                          big: true,
                        ),
                        const SizedBox(width: 14),
                        _round(Icons.check_rounded, 'Tandai selesai', () {
                          final now = app.blocks(widget.day).where((e) => e.id == b.id).firstOrNull;
                          if (now != null && !now.done) app.toggleBlock(widget.day, now);
                          Navigator.pop(context);
                        }),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _round(IconData i, String t, VoidCallback f, {bool big = false}) => Bouncy(
    label: t,
    onTap: f,
    child: Ink(
      width: big ? 80 : 60,
      height: big ? 80 : 60,
      decoration: BoxDecoration(color: big ? Colors.white : const Color(0xB3141B44), shape: BoxShape.circle),
      child: Icon(i, size: big ? 38 : 28, color: big ? const Color(0xFF2B4BDB) : Colors.white),
    ),
  );
}

class _Ring extends CustomPainter {
  const _Ring(this.v);
  final double v;

  @override
  void paint(Canvas canvas, Size s) {
    final r = (Offset.zero & s).deflate(s.width * .065);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = s.width * .045
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(r, 0, pi * 2, false, p..color = const Color(0x33FFFFFF));
    if (v > 0) canvas.drawArc(r, -pi / 2, pi * 2 * v, false, p..color = const Color(0xFFFFD27A));
  }

  @override
  bool shouldRepaint(_Ring old) => old.v != v;
}
