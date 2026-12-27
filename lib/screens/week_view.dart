import 'dart:math';

import 'package:flutter/material.dart';

import '../core/dates.dart';
import '../core/scope.dart';
import '../core/theme.dart';
import '../models/block.dart';
import '../models/task.dart';
import '../widgets/glass.dart';
import '../widgets/sky.dart';

/// Tujuh hari, masing-masing satu pita langit dari pagi ke malam.
class WeekView extends StatefulWidget {
  const WeekView({super.key, required this.onDay});
  final ValueChanged<DateTime> onDay;

  @override
  State<WeekView> createState() => _WeekViewState();
}

class _WeekViewState extends State<WeekView> {
  int _shift = 0;

  @override
  Widget build(BuildContext context) {
    final app = context.app,
        first = addDays(app.now, _shift * 7),
        days = [for (var i = 0; i < 7; i++) addDays(first, i)];
    final all = [for (final d in days) ...app.blocks(d)], pad = MediaQuery.paddingOf(context);
    final from = max(0, min(app.prefs.start - 60, all.fold(1440, (m, b) => min(m, b.start - 20))));
    final to = min(1440, max(app.prefs.end + 90, all.fold(0, (m, b) => max(m, b.end + 20))));
    final wide = MediaQuery.sizeOf(context).width >= 980,
        work = all.where((b) => b.isTask).fold(0, (n, b) => n + b.minutes);
    Widget nav(IconData i, String t, int d) => IconButton(
      tooltip: t,
      onPressed: () => setState(() => _shift += d),
      icon: Icon(i, color: Colors.white),
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(14, wide ? 18 : pad.top + 12, 14, 0),
      child: Column(
        children: [
          Padding(
            padding: EdgeInsets.only(right: wide ? 248 : 0),
            child: Glass(
              radius: 30,
              tint: const Color(0x99141B44),
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 6),
              child: Row(
                children: [
                  nav(Icons.chevron_left_rounded, 'Minggu sebelumnya', -1),
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          _shift == 0 ? '7 hari ke depan' : '${shortDate(days.first)} sampai ${shortDate(days.last)}',
                          style: ui(18, w: 720, color: Colors.white, ls: -.2, h: 1.2),
                        ),
                        Text(
                          work == 0 ? 'Belum ada jadwal' : '${span(work)} terjadwal',
                          style: ui(14, w: 480, color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                  nav(Icons.chevron_right_rounded, 'Minggu berikutnya', 1),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: LayoutBuilder(
              builder: (_, box) {
                final bottom = wide ? 18.0 : pad.bottom + 108, h = max(84.0, (box.maxHeight - bottom - 6 * 9) / 7);
                return ListView.separated(
                  padding: EdgeInsets.only(bottom: bottom),
                  itemCount: 7,
                  separatorBuilder: (_, _) => const SizedBox(height: 9),
                  itemBuilder: (_, i) => SizedBox(
                    height: h,
                    child: _Strip(days[i], from, to, index: i, onTap: () => widget.onDay(days[i])),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Strip extends StatelessWidget {
  const _Strip(this.day, this.from, this.to, {required this.index, required this.onTap});
  final DateTime day;
  final int from, to, index;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final app = context.app, c = context.c, bs = app.blocks(day), work = bs.where((b) => b.isTask);
    final today = dateKey(day) == dateKey(app.now), off = !app.prefs.days.contains(day.weekday) && bs.isEmpty;
    return Bouncy(
      radius: 24,
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 74,
            height: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            decoration: BoxDecoration(
              color: today ? c.accent : c.paper,
              borderRadius: const BorderRadius.horizontal(left: Radius.circular(24)),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(dayNames[day.weekday - 1], style: ui(14, w: 600, color: today ? c.onAccent : c.soft)),
                Text('${day.day}', style: ui(26, w: 740, color: today ? c.onAccent : c.ink, h: 1.1, ls: -.6)),
                if (work.isNotEmpty)
                  Text(
                    clockSpan(work.fold(0, (n, b) => n + b.minutes)),
                    style: ui(13, w: 560, color: today ? c.onAccent : c.soft),
                  ),
              ],
            ),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: const BorderRadius.horizontal(right: Radius.circular(24)),
              child: DecoratedBox(
                decoration: BoxDecoration(gradient: skyGradient(from, to, axis: Axis.horizontal)),
                child: LayoutBuilder(
                  builder: (_, box) {
                    double x(num m) => (m - from) / (to - from) * box.maxWidth;
                    return Stack(
                      children: [
                        for (var h = (from / 60).ceil(); h * 60 < to; h++)
                          if (h % (box.maxWidth > 560 ? 2 : 4) == 0 && x(h * 60) < box.maxWidth - 38)
                            Positioned(
                              left: x(h * 60),
                              top: 0,
                              bottom: 0,
                              child: Container(
                                padding: const EdgeInsets.only(left: 5, top: 4),
                                decoration: BoxDecoration(
                                  border: Border(left: BorderSide(color: inkAt(h * 60).withValues(alpha: .16))),
                                ),
                                child: Text(
                                  clock(h * 60),
                                  style: ui(12.5, w: 560, color: inkAt(h * 60).withValues(alpha: .85)),
                                ),
                              ),
                            ),
                        if (work.isEmpty)
                          Center(
                            child: Padding(
                              padding: const EdgeInsets.only(top: 14),
                              child: Text(
                                off ? 'Libur' : 'Kosong',
                                style: ui(15, w: 600, color: inkAt((from + to) / 2)),
                              ),
                            ),
                          ),
                        for (final (i, b) in bs.indexed) _pill(app.task(b.taskId)?.category, b, x, box.maxHeight, i),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _pill(TaskCategory? k, Block b, double Function(num) x, double h, int i) {
    final w = max(5.0, x(b.end) - x(b.start) - 2), color = hue(k ?? TaskCategory.other);
    return Positioned(
      key: ValueKey(b.id),
      left: x(b.start) + 1,
      width: w,
      top: 24,
      bottom: 9,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: Duration(milliseconds: 500 + index * 70 + i * 40),
        curve: Curves.easeOutBack,
        builder: (_, t, child) => Transform.scale(scaleY: t, alignment: Alignment.bottomCenter, child: child),
        child: Container(
          alignment: Alignment.centerLeft,
          padding: EdgeInsets.symmetric(horizontal: w > 40 ? 9 : 0),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(min(13, w / 2)),
            gradient: b.isTask
                ? LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [color.$1, color.$2])
                : null,
            color: b.isTask ? null : Colors.white.withValues(alpha: .38),
            border: Border.all(color: Colors.white.withValues(alpha: .45)),
          ),
          child: w > 54 && b.isTask
              ? Text(
                  b.title,
                  maxLines: h > 100 ? 3 : 2,
                  overflow: TextOverflow.ellipsis,
                  style: ui(
                    13.5,
                    w: 620,
                    color: Colors.white,
                    h: 1.2,
                  ).copyWith(decoration: b.done ? TextDecoration.lineThrough : null, decorationColor: Colors.white),
                )
              : null,
        ),
      ),
    );
  }
}
