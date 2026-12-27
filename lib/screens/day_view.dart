import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../core/dates.dart';
import '../core/scope.dart';
import '../core/theme.dart';
import '../models/block.dart';
import '../models/task.dart';
import '../widgets/glass.dart';
import '../widgets/sheets.dart';
import '../widgets/sky.dart';
import 'tasks_view.dart';

const _from = 4 * 60, _to = 24 * 60;

/// Satu hari sebagai langit yang digulir. Bloknya bisa digeser dan dipanjangkan langsung.
class DayView extends StatefulWidget {
  const DayView({super.key, required this.onGenerate, required this.onTasks});
  final VoidCallback onGenerate, onTasks;

  @override
  State<DayView> createState() => _DayViewState();
}

class _DayViewState extends State<DayView> {
  static const px = 1.6;
  final _scroll = ScrollController(initialScrollOffset: (7 * 60 - _from) * px);
  DateTime? _shown;
  int _gen = -1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final app = context.app;
    if (_shown == app.day && _gen == app.generation) return;
    final first = _shown == null;
    _shown = app.day;
    _gen = app.generation;
    WidgetsBinding.instance.addPostFrameCallback((_) => _reveal(jump: first));
  }

  /// Menggulir ke blok berikutnya, atau ke awal jam kerja kalau masih kosong.
  void _reveal({bool jump = false}) {
    if (!mounted || !_scroll.hasClients) return;
    final app = context.readApp, today = dateKey(app.day) == dateKey(app.now), m = app.now.hour * 60 + app.now.minute;
    final next = app.blocks(app.day).where((b) => b.isTask && !b.done && (!today || b.end > m)).firstOrNull;
    final at = next?.start ?? (today && m > app.prefs.start ? m : app.prefs.start);
    final y = ((at - _from - 60) * px).clamp(0.0, _scroll.position.maxScrollExtent);
    jump || context.calm
        ? _scroll.jumpTo(y)
        : _scroll.animateTo(y, duration: const Duration(milliseconds: 700), curve: Curves.easeInOutCubic);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app, bs = app.blocks(app.day), m = app.now.hour * 60 + app.now.minute;
    final today = dateKey(app.day) == dateKey(app.now), pad = MediaQuery.paddingOf(context);
    final wide = MediaQuery.sizeOf(context).width >= 980, top = (wide ? 0 : pad.top) + 96.0;
    const height = (_to - _from) * px;
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: skyAt(_from)),
        SingleChildScrollView(
          controller: _scroll,
          padding: EdgeInsets.only(top: top - 40),
          child: Column(
            children: [
              SizedBox(
                height: height,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      top: -top,
                      left: 0,
                      right: 0,
                      height: top + 1,
                      child: ColoredBox(color: skyAt(_from)),
                    ),
                    Positioned.fill(
                      child: DaySky(from: _from, to: _to, scroll: _scroll),
                    ),
                    for (var h = _from ~/ 60 + 1; h < 24; h++)
                      Positioned(
                        top: (h * 60 - _from) * px - 10,
                        left: 14,
                        right: 14,
                        child: Row(
                          children: [
                            SizedBox(
                              width: 46,
                              child: Text(
                                clock(h * 60),
                                style: ui(14, w: 600, color: inkAt(h * 60).withValues(alpha: .86)),
                              ),
                            ),
                            Expanded(child: Container(height: 1, color: inkAt(h * 60).withValues(alpha: .16))),
                          ],
                        ),
                      ),
                    for (final (i, b) in bs.indexed)
                      _BlockCard(
                        b,
                        key: ValueKey(b.id),
                        index: i,
                        px: px,
                        day: app.day,
                        now: today && b.start <= m && b.end > m,
                      ),
                    if (today && m > _from) _NowLine(minute: m, px: px),
                  ],
                ),
              ),
              ColoredBox(
                color: skyAt(_to),
                child: SizedBox(height: wide ? 60 : pad.bottom + 130, width: double.infinity),
              ),
            ],
          ),
        ),
        Positioned(top: wide ? 18 : pad.top + 12, left: 14, right: wide ? 262 : 14, child: const _DayBar()),
        if (bs.isEmpty)
          Positioned(
            left: 16,
            right: 16,
            bottom: wide ? 40 : pad.bottom + 112,
            child: Center(
              child: _Nothing(onGenerate: widget.onGenerate, onTasks: widget.onTasks),
            ),
          ),
      ],
    );
  }
}

class _DayBar extends StatelessWidget {
  const _DayBar();

  @override
  Widget build(BuildContext context) {
    final app = context.app, bs = app.blocks(app.day).where((b) => b.isTask), n = bs.length;
    final done = bs.where((b) => b.done).length;
    Widget b(IconData i, String t, VoidCallback f) => IconButton(
      tooltip: t,
      onPressed: f,
      icon: Icon(i, color: Colors.white),
    );
    return Glass(
      radius: 30,
      tint: const Color(0x99141B44),
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 6),
      child: Row(
        children: [
          b(Icons.chevron_left_rounded, 'Hari sebelumnya', () => app.openDay(addDays(app.day, -1))),
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => app.openDay(app.now),
              child: Column(
                children: [
                  Text(
                    relativeDay(app.day, app.now).split(',').first,
                    style: ui(18, w: 720, color: Colors.white, ls: -.2, h: 1.2),
                  ),
                  Text(
                    n == 0 ? longDate(app.day) : '${shortDate(app.day)}, $done dari $n selesai',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ui(14, w: 480, color: Colors.white),
                  ),
                ],
              ),
            ),
          ),
          if (n > 0) b(Icons.copy_rounded, 'Salin jadwal', () => copyDay(context, app.day)),
          b(Icons.chevron_right_rounded, 'Hari berikutnya', () => app.openDay(addDays(app.day, 1))),
        ],
      ),
    );
  }
}

class _Nothing extends StatelessWidget {
  const _Nothing({required this.onGenerate, required this.onTasks});
  final VoidCallback onGenerate, onTasks;

  @override
  Widget build(BuildContext context) {
    final app = context.app, c = context.c, any = app.open.isNotEmpty;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 440),
      child: Container(
        padding: const EdgeInsets.fromLTRB(22, 20, 22, 20),
        decoration: BoxDecoration(
          color: c.paper,
          borderRadius: BorderRadius.circular(30),
          boxShadow: const [BoxShadow(color: Color(0x40101A3E), blurRadius: 40, offset: Offset(0, 16))],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              any ? 'Langitnya masih kosong' : 'Mulai dari satu tugas',
              style: ui(22, w: 720, color: c.ink, ls: -.5),
            ),
            const SizedBox(height: 5),
            Text(
              any
                  ? '${app.open.length} tugas siap ditaruh. Yang penting masuk jam segarmu, sisanya mengisi sela.'
                  : 'Tulis yang mau dikerjakan, nanti waktunya dicarikan.',
              style: ui(16, color: c.soft, h: 1.45),
            ),
            const SizedBox(height: 15),
            any
                ? PillButton(Icons.auto_awesome_rounded, 'Susun jadwal', onGenerate, filled: true)
                : PillButton(Icons.edit_rounded, 'Tulis tugas', onTasks, filled: true),
          ],
        ),
      ),
    );
  }
}

/// Garis jam sekarang, ditandai matahari di siang hari dan bulan di malam hari.
class _NowLine extends StatelessWidget {
  const _NowLine({required this.minute, required this.px});
  final int minute;
  final double px;

  @override
  Widget build(BuildContext context) => Positioned(
    top: (minute - _from) * px - 40,
    left: 0,
    right: 0,
    height: 80,
    child: IgnorePointer(child: CustomPaint(painter: _NowPainter(minute))),
  );
}

class _NowPainter extends CustomPainter {
  const _NowPainter(this.minute);
  final int minute;

  @override
  void paint(Canvas canvas, Size s) {
    final y = s.height / 2, sun = minute >= 345 && minute <= 1095;
    canvas.drawLine(
      Offset(44, y),
      Offset(s.width - 14, y),
      Paint()
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round
        ..shader = LinearGradient(
          colors: [sun ? const Color(0xFFFFC04D) : const Color(0xFFDDE5FF), const Color(0x00FFFFFF)],
        ).createShader(Rect.fromLTWH(44, y, s.width - 58, 1)),
    );
    paintOrb(canvas, Offset(33, y), 13, sun);
  }

  @override
  bool shouldRepaint(_NowPainter old) => old.minute != minute;
}

class _BlockCard extends StatefulWidget {
  const _BlockCard(this.b, {super.key, required this.index, required this.px, required this.day, required this.now});
  final Block b;
  final int index;
  final double px;
  final DateTime day;
  final bool now;

  @override
  State<_BlockCard> createState() => _BlockCardState();
}

class _BlockCardState extends State<_BlockCard> with SingleTickerProviderStateMixin {
  late final _in = AnimationController(vsync: this, duration: const Duration(milliseconds: 760));
  double _dy = 0, _dh = 0;
  bool _held = false;

  @override
  void initState() {
    super.initState();
    // masuk bergantian, seperti kartu yang dilempar ke tempatnya
    Future<void>.delayed(Duration(milliseconds: min(widget.index, 12) * 70), () {
      if (mounted) context.calm ? _in.value = 1 : _in.forward();
    });
  }

  @override
  void dispose() {
    _in.dispose();
    super.dispose();
  }

  int _snap(double d) => (d / widget.px / 5).round() * 5;
  int get _start => (widget.b.start + _snap(_dy)).clamp(_from, _to - widget.b.minutes);
  int get _end => (_start + max(10, widget.b.minutes + _snap(_dh))).clamp(_start + 10, _to).toInt();

  void _grab() => setState(() => _held = true);
  void _drop() {
    final s = _start, e = _end;
    setState(() {
      _held = false;
      _dy = _dh = 0;
    });
    if (s != widget.b.start || e != widget.b.end) {
      final app = context.readApp;
      app.move(widget.day, widget.b, s, e);
      toast(
        ScaffoldMessenger.of(context),
        s == widget.b.start ? 'Lamanya jadi ${span(e - s)}' : 'Dipindah ke ${clock(s)}',
        action: 'Batalkan',
        onAction: app.undo,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.b, h = max(26.0, (_end - _start) * widget.px - 3);
    return AnimatedPositioned(
      duration: Duration(milliseconds: _held || context.calm ? 0 : 480),
      curve: Curves.easeOutCubic,
      top: (_held ? (b.start - _from) * widget.px + _dy : (_start - _from) * widget.px) + 1.5,
      left: 66,
      right: 14,
      height: h,
      child: AnimatedBuilder(
        animation: _in,
        builder: (_, child) {
          final t = Curves.easeOutBack.transform(_in.value), o = Curves.easeOut.transform(_in.value);
          return Opacity(
            opacity: o,
            child: Transform(
              alignment: Alignment.centerLeft,
              transform: Matrix4.translationValues(-150 * (1 - t), 60 * (1 - t), 0)
                ..rotateZ(-.13 * (1 - t))
                ..scaleByDouble(.7 + .3 * t, .7 + .3 * t, 1, 1),
              child: child,
            ),
          );
        },
        child: Align(
          alignment: Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            // tetikus bisa langsung menyeret, sentuhan perlu ditahan dulu supaya tetap bisa menggulir
            child: GestureDetector(
              supportedDevices: const {PointerDeviceKind.mouse},
              onVerticalDragStart: (_) => _grab(),
              onVerticalDragUpdate: (d) => setState(() => _dy += d.delta.dy),
              onVerticalDragEnd: (_) => _drop(),
              child: GestureDetector(
                onLongPressStart: (_) => _grab(),
                onLongPressMoveUpdate: (d) => setState(() => _dy = d.offsetFromOrigin.dy),
                onLongPressEnd: (_) => _drop(),
                child: AnimatedScale(
                  scale: _held ? 1.03 : 1,
                  duration: const Duration(milliseconds: 180),
                  child: b.isTask ? _task(context, h) : _rest(h),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _rest(double h) => GestureDetector(
    onTap: () => showBlockSheet(context, widget.day, widget.b.id),
    child: Container(
      height: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .34),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white.withValues(alpha: .6)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Row(
        children: [
          Icon(Icons.local_cafe_rounded, size: 21, color: inkAt(_start + 30)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _held ? '${clock(_start)} sampai ${clock(_end)}' : widget.b.title,
              style: ui(15.5, w: 620, color: inkAt(_start + 30)),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _task(BuildContext context, double h) {
    final app = context.app, b = widget.b, t = app.task(b.taskId), k = hue(t?.category ?? TaskCategory.other);
    final small = h < 58, roomy = h > 104;
    return AnimatedOpacity(
      opacity: b.done ? .62 : 1,
      duration: const Duration(milliseconds: 300),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(small ? 15 : 24),
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [k.$1, k.$2]),
          border: Border.all(
            color: Colors.white.withValues(alpha: widget.now ? 1 : .34),
            width: widget.now ? 2.6 : 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: k.$2.withValues(alpha: _held ? .6 : .34),
              blurRadius: _held ? 40 : 20,
              offset: Offset(0, _held ? 20 : 8),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: () => showBlockSheet(context, widget.day, b.id),
            child: Stack(
              children: [
                Positioned.fill(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(small ? 0 : 2, 0, 14, 0),
                    child: Row(
                      crossAxisAlignment: roomy ? CrossAxisAlignment.start : CrossAxisAlignment.center,
                      children: [
                        if (h >= 34)
                          SizedBox(
                            width: 48,
                            height: min(48, h - 4),
                            child: OverflowBox(
                              maxHeight: 48,
                              child: Checkmark(
                                done: b.done,
                                color: Colors.white,
                                size: small ? 21 : 26,
                                label: b.done ? 'Tandai belum selesai' : 'Tandai selesai',
                                onTap: () => app.toggleBlock(widget.day, b),
                              ),
                            ),
                          )
                        else
                          const SizedBox(width: 14),
                        Expanded(
                          child: Padding(
                            padding: EdgeInsets.only(top: roomy ? 11 : 0),
                            child: Column(
                              mainAxisAlignment: roomy ? MainAxisAlignment.start : MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  small ? '${b.title}, ${clock(_start)}' : b.title,
                                  maxLines: roomy ? 2 : 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: ui(small ? 14.5 : 17, w: 680, color: Colors.white, h: 1.2, ls: -.1).copyWith(
                                    decoration: b.done ? TextDecoration.lineThrough : null,
                                    decorationColor: Colors.white,
                                  ),
                                ),
                                if (!small) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    '${clock(_start)} sampai ${clock(_end)}, ${span(_end - _start)}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: ui(14, w: 520, color: Colors.white),
                                  ),
                                ],
                                if (roomy && b.reason.isNotEmpty) ...[
                                  const SizedBox(height: 7),
                                  Flexible(
                                    child: Text(
                                      b.reason,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: ui(14.5, color: const Color(0xEBFFFFFF), h: 1.35),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        if (b.locked)
                          Padding(
                            padding: EdgeInsets.only(left: 6, top: roomy ? 14 : 0),
                            child: const Icon(
                              Icons.lock_rounded,
                              size: 18,
                              color: Colors.white,
                              semanticLabel: 'Dikunci',
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                if (h > 44)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: 17,
                    child: MouseRegion(
                      cursor: SystemMouseCursors.resizeUpDown,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onVerticalDragStart: (_) => _grab(),
                        onVerticalDragUpdate: (d) => setState(() => _dh += d.delta.dy),
                        onVerticalDragEnd: (_) => _drop(),
                        child: Center(
                          child: Container(
                            // di blok pendek pegangannya tetap ada, hanya garisnya yang tidak digambar
                            width: small ? 0 : 34,
                            height: 4,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: .6),
                              borderRadius: BorderRadius.circular(9),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
