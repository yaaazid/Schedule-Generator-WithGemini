import 'dart:async';

import 'package:flutter/material.dart';

import '../core/dates.dart';
import '../core/scope.dart';
import '../core/theme.dart';
import '../widgets/glass.dart';
import '../widgets/sheets.dart';
import '../widgets/sky.dart';
import 'day_view.dart';
import 'tasks_view.dart';
import 'week_view.dart';

enum View3 { tasks, day, week }

class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  View3 _view = View3.day;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 30), (_) => context.readApp.tick());
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  bool get _wide => MediaQuery.sizeOf(context).width >= 980;

  Future<void> _generate() async {
    final app = context.readApp, m = ScaffoldMessenger.of(context), week = _view == View3.week;
    if (app.open.isEmpty) {
      toast(m, 'Belum ada tugas yang bisa disusun');
      return;
    }
    final today = dateOnly(app.now), days = <DateTime>[];
    if (week) {
      for (var i = 0; days.length < 7 && i < 7; i++) {
        final d = addDays(today, i);
        if (app.prefs.days.contains(d.weekday)) days.add(d);
      }
    } else {
      days.add(app.day.isBefore(today) ? today : app.day);
      if (app.day.isBefore(today)) app.openDay(today);
      if (_view == View3.tasks && !_wide) setState(() => _view = View3.day);
    }
    await app.generate(days);
    if (!mounted) return;
    final left = app.leftovers.length;
    final over = !week && days.single == today && app.now.hour * 60 + app.now.minute + 10 > app.prefs.end;
    if (app.notice != null) {
      toast(m, app.notice!);
    } else if (left > 0 && over) {
      toast(
        m,
        'Jam kerja hari ini sudah lewat',
        action: 'Susun besok',
        onAction: () {
          app.openDay(addDays(today, 1));
          _generate();
        },
      );
    } else if (left > 0) {
      toast(
        m,
        '$left tugas belum kebagian waktu',
        action: week ? 'Batalkan' : 'Susun 7 hari',
        onAction: week
            ? app.undo
            : () {
                setState(() => _view = View3.week);
                _generate();
              },
      );
    } else if (app.summary.isNotEmpty) {
      toast(m, app.summary, action: 'Batalkan', onAction: app.undo);
    }
  }

  void _openDay(DateTime d) {
    context.readApp.openDay(d);
    setState(() => _view = View3.day);
  }

  Widget _page(View3 v) => switch (v) {
    View3.tasks => const TasksView(key: ValueKey(0)),
    View3.day => DayView(
      key: const ValueKey(1),
      onGenerate: _generate,
      onTasks: () => setState(() => _view = View3.tasks),
    ),
    View3.week => WeekView(key: const ValueKey(2), onDay: _openDay),
  };

  Widget _switch(Widget child) => AnimatedSwitcher(
    duration: Duration(milliseconds: context.calm ? 0 : 420),
    switchInCurve: Curves.easeOutCubic,
    switchOutCurve: Curves.easeInCubic,
    layoutBuilder: (cur, prev) => Stack(fit: StackFit.expand, children: [...prev, ?cur]),
    child: child,
  );

  @override
  Widget build(BuildContext context) {
    final app = context.app, n = app.now, m = MediaQuery.of(context);
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          NowSky(minute: n.hour * 60 + n.minute, orb: false),
          if (_wide)
            _buildWide(app.busy)
          else ...[
            _switch(_page(_view)),
            Positioned(
              left: 12,
              right: 12,
              bottom: m.padding.bottom + 12,
              child: Center(
                child: _Dock(
                  view: _view,
                  busy: app.busy,
                  onView: (v) => setState(() => _view = v),
                  onGenerate: _generate,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildWide(bool busy) {
    final c = context.c, view = _view == View3.tasks ? View3.day : _view;
    return Padding(
      padding: const EdgeInsets.all(18),
      child: Row(
        children: [
          SizedBox(
            width: 410,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(34),
              child: ColoredBox(
                color: c.paper,
                child: Column(
                  children: [
                    const Expanded(child: TasksView()),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
                      child: _GenerateButton(
                        busy: busy,
                        label: view == View3.week ? 'Susun 7 hari' : 'Susun ${_dayLabel()}',
                        onTap: _generate,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(34),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _switch(_page(view)),
                  Positioned(
                    top: 18,
                    right: 18,
                    child: SizedBox(
                      width: 230,
                      child: _ViewToggle(
                        week: view == View3.week,
                        onChanged: (w) => setState(() => _view = w ? View3.week : View3.day),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _dayLabel() {
    final app = context.app;
    return app.day.isBefore(dateOnly(app.now)) ? 'hari ini' : inlineDay(app.day, app.now);
  }
}

class _ViewToggle extends StatelessWidget {
  const _ViewToggle({required this.week, required this.onChanged});
  final bool week;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: context.c.paper,
      borderRadius: BorderRadius.circular(99),
      boxShadow: const [BoxShadow(color: Color(0x33101A3E), blurRadius: 24, offset: Offset(0, 8))],
    ),
    child: Segmented(items: const {false: 'Hari', true: 'Minggu'}, value: week, onChanged: onChanged),
  );
}

class _GenerateButton extends StatelessWidget {
  const _GenerateButton({required this.busy, required this.label, required this.onTap});
  final bool busy;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Bouncy(
    radius: 24,
    onTap: busy ? null : onTap,
    child: Ink(
      height: 60,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(colors: [Color(0xFF2B4BDB), Color(0xFF7A45DC)]),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _Spark(busy: busy),
          const SizedBox(width: 10),
          Text(busy ? 'Gemini sedang menyusun' : label, style: ui(17, w: 700, color: Colors.white)),
        ],
      ),
    ),
  );
}

class _Spark extends StatefulWidget {
  const _Spark({required this.busy});
  final bool busy;

  @override
  State<_Spark> createState() => _SparkState();
}

class _SparkState extends State<_Spark> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));

  @override
  void didUpdateWidget(_Spark old) {
    super.didUpdateWidget(old);
    if (widget.busy == old.busy) return;
    widget.busy ? _c.repeat() : _c.reset();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RotationTransition(
    turns: _c,
    child: const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 24),
  );
}

/// Menu bawah di ponsel, dengan tombol susun di tengahnya.
class _Dock extends StatelessWidget {
  const _Dock({required this.view, required this.busy, required this.onView, required this.onGenerate});
  final View3 view;
  final bool busy;
  final ValueChanged<View3> onView;
  final VoidCallback onGenerate;

  @override
  Widget build(BuildContext context) {
    Widget tab(View3 v, IconData i, String t) => Expanded(
      child: Semantics(
        selected: view == v,
        child: Bouncy(
          onTap: () => onView(v),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 260),
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: view == v ? .22 : 0),
              borderRadius: BorderRadius.circular(99),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(i, color: Colors.white, size: 25),
                Text(t, style: ui(13, w: 620, color: Colors.white, h: 1.3)),
              ],
            ),
          ),
        ),
      ),
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 460),
      child: Glass(
        radius: 99,
        tint: const Color(0xB3141B44),
        padding: const EdgeInsets.all(7),
        child: Row(
          children: [
            tab(View3.tasks, Icons.checklist_rounded, 'Tugas'),
            tab(View3.day, Icons.wb_sunny_rounded, 'Hari'),
            tab(View3.week, Icons.view_week_rounded, 'Minggu'),
            const SizedBox(width: 6),
            Bouncy(
              label: view == View3.week ? 'Susun 7 hari' : 'Susun jadwal',
              onTap: busy ? null : onGenerate,
              child: Ink(
                height: 58,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(99),
                  gradient: const LinearGradient(colors: [Color(0xFF3C5CF0), Color(0xFF8A4FE0)]),
                ),
                child: Row(
                  children: [
                    _Spark(busy: busy),
                    const SizedBox(width: 7),
                    Text('Susun', style: ui(16, w: 700, color: Colors.white)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
