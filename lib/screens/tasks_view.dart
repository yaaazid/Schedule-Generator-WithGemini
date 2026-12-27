import 'package:flutter/material.dart';

import '../core/dates.dart';
import '../core/scope.dart';
import '../core/theme.dart';
import '../models/task.dart';
import '../services/app_state.dart';
import '../services/quick_add.dart';
import '../widgets/glass.dart';
import '../widgets/sheets.dart';

const _samples = [
  'Revisi laporan magang 2 jam penting sebelum besok',
  'Rapat tim 45 menit besok jam 10',
  'Belajar animasi Flutter 90 menit',
  'Balas email klien 30 menit',
  'Beres-beres kamar 30 menit santai',
  'Lari sore 45 menit',
];

class TasksView extends StatefulWidget {
  const TasksView({super.key});

  @override
  State<TasksView> createState() => _TasksViewState();
}

class _TasksViewState extends State<TasksView> {
  final _text = TextEditingController(), _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _text.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _add() {
    final app = context.readApp, q = QuickAdd.parse(_text.text, app.now);
    if (q == null) return;
    app.add(q.toTask(app.newId(), app.now));
    _text.clear();
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app, c = context.c, wide = MediaQuery.sizeOf(context).width >= 980;
    final open = app.open
      ..sort((a, b) {
        final x = a.fixedAt ?? a.deadline, y = b.fixedAt ?? b.deadline;
        if (x != y) return x == null ? 1 : (y == null ? -1 : x.compareTo(y));
        return b.priority.weight - a.priority.weight;
      });
    final done = [
      for (final t in app.tasks)
        if (t.done) t,
    ];
    final q = QuickAdd.parse(_text.text, app.now), total = open.fold(0, (n, t) => n + t.minutes);
    final pad = MediaQuery.paddingOf(context);
    return ColoredBox(
      color: c.paper,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: CustomScrollView(
            slivers: [
              SliverPadding(
                padding: EdgeInsets.fromLTRB(18, (wide ? 0 : pad.top) + 18, 18, 0),
                sliver: SliverList.list(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Tugas', style: ui(32, w: 740, color: c.ink, ls: -1, h: 1.1)),
                              const SizedBox(height: 2),
                              Text(
                                open.isEmpty ? 'Belum ada yang menunggu' : '${open.length} menunggu, ${span(total)}',
                                style: ui(15, color: c.soft),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Isi lengkap',
                          onPressed: () => showTaskSheet(context),
                          icon: Icon(Icons.playlist_add_rounded, color: c.ink, size: 28),
                        ),
                        IconButton(
                          tooltip: 'Pengaturan',
                          onPressed: () => showSettingsSheet(context),
                          icon: Icon(Icons.tune_rounded, color: c.ink, size: 26),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _text,
                      focusNode: _focus,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _add(),
                      style: ui(16, w: 520, color: c.ink),
                      decoration: field(
                        context,
                        'Rapat tim 45 menit besok jam 10',
                        suffix: IconButton(
                          tooltip: 'Tambah tugas',
                          onPressed: q == null ? null : _add,
                          icon: Icon(Icons.arrow_upward_rounded, color: q == null ? c.soft : c.accent),
                        ),
                      ),
                    ),
                    AnimatedSize(
                      duration: Duration(milliseconds: context.calm ? 1 : 260),
                      curve: Curves.easeOutCubic,
                      alignment: Alignment.topCenter,
                      child: q == null
                          ? const SizedBox(width: double.infinity, height: 14)
                          : Padding(padding: const EdgeInsets.fromLTRB(4, 12, 4, 14), child: _Preview(q, app.now)),
                    ),
                  ],
                ),
              ),
              if (open.isEmpty && done.isEmpty)
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  sliver: SliverToBoxAdapter(child: _Empty(onSample: () => app.addAll(_samples))),
                ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                sliver: SliverList.list(
                  children: [
                    for (final t in open) _TaskRow(t, key: ValueKey(t.id)),
                    if (done.isNotEmpty) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 18, 4, 2),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text('Selesai', style: ui(16, w: 680, color: c.ink)),
                            ),
                            TextButton(
                              onPressed: () {
                                app.clearDone();
                                toast(
                                  ScaffoldMessenger.of(context),
                                  'Dibersihkan',
                                  action: 'Batalkan',
                                  onAction: app.undo,
                                );
                              },
                              child: Text('Bersihkan', style: ui(14.5, w: 620, color: c.accent)),
                            ),
                          ],
                        ),
                      ),
                      for (final t in done) _TaskRow(t, key: ValueKey(t.id)),
                    ],
                    SizedBox(height: wide ? 12 : pad.bottom + 120),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Yang terbaca dari kalimatnya, sebelum ditambahkan.
class _Preview extends StatelessWidget {
  const _Preview(this.q, this.now);
  final QuickAdd q;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final c = context.c, at = q.fixedAt, due = q.deadline;
    Widget tag(IconData i, String t, Color k) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(i, size: 17, color: k),
        const SizedBox(width: 5),
        Text(t, style: ui(14.5, w: 580, color: c.ink)),
      ],
    );
    return Wrap(
      spacing: 14,
      runSpacing: 6,
      children: [
        tag(icon(q.category), q.category.label, hue(q.category).$1),
        tag(Icons.schedule_rounded, span(q.minutes ?? 45), c.soft),
        if (at != null)
          tag(Icons.push_pin_rounded, '${relativeDay(at, now)}, ${clock(at.hour * 60 + at.minute)}', c.accent),
        if (due != null) tag(Icons.flag_rounded, 'Tenggat ${inlineDay(due, now)}', c.warn),
        if (q.priority != null)
          tag(Icons.priority_high_rounded, 'Prioritas ${q.priority!.label.toLowerCase()}', c.warn),
      ],
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.onSample});
  final VoidCallback onSample;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 18, 4, 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Tulis seperti bicara', style: ui(20, w: 700, color: context.c.ink, ls: -.3)),
        const SizedBox(height: 6),
        Text(
          'Sebut tugasnya, lamanya, dan kapan. Jam, tenggat, dan prioritasnya dibaca sendiri dari kalimatmu.',
          style: ui(16, color: context.c.soft, h: 1.5),
        ),
        const SizedBox(height: 16),
        PillButton(Icons.auto_awesome_rounded, 'Isi dengan contoh', onSample),
      ],
    ),
  );
}

class _TaskRow extends StatelessWidget {
  const _TaskRow(this.t, {super.key});
  final Task t;

  String _note(AppState app) {
    final at = t.fixedAt, due = t.deadline, left = app.remaining(t);
    return [
      span(t.minutes),
      if (at != null) '${relativeDay(at, app.now)} ${clock(at.hour * 60 + at.minute)}',
      if (due != null && !t.done)
        dateOnly(due).isBefore(dateOnly(app.now)) ? 'lewat tenggat' : 'tenggat ${inlineDay(due, app.now)}',
      if (!t.done && left == 0) 'terjadwal' else if (!t.done && left < t.minutes) 'sisa ${span(left)}',
    ].join(', ');
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app, c = context.c, k = hue(t.category).$1;
    final late = t.deadline != null && !t.done && dateOnly(t.deadline!).isBefore(dateOnly(app.now));
    return Material(
      type: MaterialType.transparency,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => showTaskSheet(context, task: t),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 5, 12, 5),
          child: Row(
            children: [
              Checkmark(
                done: t.done,
                color: k,
                label: t.done ? 'Tandai belum selesai' : 'Tandai selesai',
                onTap: () => app.toggleTask(t),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: ui(
                        16.5,
                        w: 620,
                        color: t.done ? c.soft : c.ink,
                        h: 1.25,
                      ).copyWith(decoration: t.done ? TextDecoration.lineThrough : null),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _note(app),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ui(14, w: late ? 620 : 450, color: late ? c.warn : c.soft),
                    ),
                  ],
                ),
              ),
              if (t.priority == Priority.high && !t.done)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Icon(Icons.priority_high_rounded, size: 21, color: c.warn, semanticLabel: 'Prioritas tinggi'),
                ),
              const SizedBox(width: 8),
              Icon(icon(t.category), size: 21, color: k, semanticLabel: t.category.label),
            ],
          ),
        ),
      ),
    );
  }
}

/// Lingkaran centang. Isinya membesar dari tengah saat selesai.
class Checkmark extends StatelessWidget {
  const Checkmark({
    super.key,
    required this.done,
    required this.color,
    required this.onTap,
    this.label,
    this.size = 26,
  });
  final bool done;
  final Color color;
  final VoidCallback onTap;
  final String? label;
  final double size;

  @override
  Widget build(BuildContext context) => Bouncy(
    label: label,
    onTap: onTap,
    child: SizedBox.square(
      dimension: 48,
      child: Center(
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: done ? 1 : 0),
          duration: Duration(milliseconds: context.calm ? 0 : 420),
          curve: Curves.easeOutBack,
          builder: (_, t, _) => Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: color, width: 2.4),
              color: color.withValues(alpha: t.clamp(0, 1)),
            ),
            child: Transform.scale(
              scale: t.clamp(0, 1.2),
              child: Icon(
                Icons.check_rounded,
                size: size * .7,
                color: ThemeData.estimateBrightnessForColor(color) == Brightness.light
                    ? const Color(0xFF1B2450)
                    : Colors.white,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
