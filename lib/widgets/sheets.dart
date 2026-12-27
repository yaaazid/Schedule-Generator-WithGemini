import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/dates.dart';
import '../core/scope.dart';
import '../core/theme.dart';
import '../models/block.dart';
import '../models/prefs.dart';
import '../models/task.dart';
import '../screens/focus_screen.dart';
import '../services/app_state.dart';
import 'glass.dart';

Future<void> _sheet(BuildContext context, WidgetBuilder body) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: context.c.paper,
  constraints: const BoxConstraints(maxWidth: 560),
  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
  builder: (c) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(c).bottom),
    child: SafeArea(
      top: false,
      child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(22, 24, 22, 26), child: body(c)),
    ),
  ),
);

class _Label extends StatelessWidget {
  const _Label(this.text, {this.value});
  final String text;
  final String? value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 9),
    child: Row(
      children: [
        Expanded(
          child: Text(text, style: ui(15, w: 640, color: context.c.ink)),
        ),
        if (value != null) Text(value!, style: ui(15, w: 600, color: context.c.accent)),
      ],
    ),
  );
}

class PillButton extends StatelessWidget {
  const PillButton(this.icon, this.text, this.onTap, {super.key, this.filled = false, this.expand = false});
  final IconData? icon;
  final String text;
  final VoidCallback? onTap;
  final bool filled, expand;

  @override
  Widget build(BuildContext context) {
    final c = context.c, off = onTap == null, fg = filled ? c.onAccent : c.ink;
    return Opacity(
      opacity: off ? .5 : 1,
      child: Bouncy(
        onTap: onTap,
        child: Ink(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          decoration: BoxDecoration(color: filled ? c.accent : c.line, borderRadius: BorderRadius.circular(99)),
          child: Row(
            mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[Icon(icon, size: 21, color: fg), const SizedBox(width: 8)],
              Flexible(
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ui(15, w: 660, color: fg),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice(this.text, this.on, this.onTap, {this.icon, this.color});
  final String text;
  final bool on;
  final VoidCallback onTap;
  final IconData? icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.c, bg = color ?? c.accent, fg = on ? (color == null ? c.onAccent : Colors.white) : c.ink;
    return Semantics(
      selected: on,
      child: Bouncy(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          height: 44,
          constraints: const BoxConstraints(minWidth: 44),
          padding: const EdgeInsets.symmetric(horizontal: 15),
          decoration: BoxDecoration(color: on ? bg : c.line, borderRadius: BorderRadius.circular(99)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[Icon(icon, size: 19, color: on ? fg : color ?? fg), const SizedBox(width: 7)],
              Text(text, style: ui(14.5, w: 600, color: fg)),
            ],
          ),
        ),
      ),
    );
  }
}

InputDecoration field(BuildContext context, String hint, {Widget? prefix, Widget? suffix}) {
  final c = context.c;
  OutlineInputBorder b(Color k, double w) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(20),
    borderSide: BorderSide(color: k, width: w),
  );
  return InputDecoration(
    hintText: hint,
    hintStyle: ui(16, color: c.soft),
    prefixIcon: prefix,
    suffixIcon: suffix,
    filled: true,
    fillColor: c.card,
    contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
    enabledBorder: b(c.line, 1),
    focusedBorder: b(c.accent, 2),
  );
}

/* ================= tugas ================= */
void showTaskSheet(BuildContext context, {Task? task}) => _sheet(context, (_) => _TaskForm(task));

class _TaskForm extends StatefulWidget {
  const _TaskForm(this.task);
  final Task? task;

  @override
  State<_TaskForm> createState() => _TaskFormState();
}

class _TaskFormState extends State<_TaskForm> {
  late final AppState app = context.readApp;
  late Task t = widget.task ?? Task(id: app.newId(), name: '', minutes: 45, createdAt: app.now);
  late final _name = TextEditingController(text: t.name), _notes = TextEditingController(text: t.notes);

  @override
  void dispose() {
    _name.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _set(Task v) => setState(() => t = v);

  Future<DateTime?> _pick(DateTime? now, {required bool time}) async {
    final today = dateOnly(app.now), from = now ?? app.now;
    final d = await showDatePicker(
      context: context,
      initialDate: from.isBefore(today) ? today : from,
      firstDate: today,
      lastDate: addDays(today, 730),
      helpText: time ? 'Hari' : 'Tenggat',
    );
    if (d == null || !mounted) return null;
    if (!time) return DateTime(d.year, d.month, d.day, 23, 59);
    final h = await showTimePicker(
      context: context,
      initialTime: now == null ? const TimeOfDay(hour: 10, minute: 0) : TimeOfDay.fromDateTime(now),
      helpText: 'Jam mulai',
      builder: (c, w) => MediaQuery(data: MediaQuery.of(c).copyWith(alwaysUse24HourFormat: true), child: w!),
    );
    return h == null ? null : DateTime(d.year, d.month, d.day, h.hour, h.minute);
  }

  Widget _date(String label, DateTime? v, bool time, ValueChanged<DateTime?> set) => Row(
    children: [
      Expanded(
        child: PillButton(
          time ? Icons.push_pin_rounded : Icons.flag_rounded,
          v == null
              ? label
              : '${relativeDay(v, app.now)}${time || v.minute != 59 ? ', ${clock(v.hour * 60 + v.minute)}' : ''}',
          () async {
            final d = await _pick(v, time: time);
            if (d != null) set(d);
          },
          expand: true,
        ),
      ),
      if (v != null) IconButton(onPressed: () => set(null), tooltip: 'Hapus', icon: const Icon(Icons.close_rounded)),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final c = context.c, edit = widget.task != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(edit ? 'Ubah tugas' : 'Tugas baru', style: ui(25, w: 720, color: c.ink, ls: -.6)),
            ),
            if (edit)
              IconButton(
                tooltip: 'Hapus tugas',
                onPressed: () {
                  Navigator.pop(context);
                  app.remove(widget.task!);
                },
                icon: Icon(Icons.delete_outline_rounded, color: c.warn),
              ),
          ],
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _name,
          autofocus: !edit,
          textCapitalization: TextCapitalization.sentences,
          style: ui(17, w: 560, color: c.ink),
          onChanged: (_) => setState(() {}),
          decoration: field(context, 'Mau mengerjakan apa?'),
        ),
        _Label('Lama', value: span(t.minutes)),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final m in {15, 30, 45, 60, 90, 120, 180, t.minutes}.toList()..sort())
              _Choice(span(m), t.minutes == m, () => _set(t.copyWith(minutes: m))),
          ],
        ),
        const _Label('Prioritas'),
        Segmented(
          items: {for (final p in Priority.values.reversed) p: p.label},
          value: t.priority,
          onChanged: (p) => _set(t.copyWith(priority: p)),
        ),
        const _Label('Kategori'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final k in TaskCategory.values)
              _Choice(
                k.label,
                t.category == k,
                () => _set(t.copyWith(category: k)),
                icon: icon(k),
                color: hue(k).$1,
              ),
          ],
        ),
        const _Label('Waktu'),
        _date('Tambah tenggat', t.deadline, false, (d) => _set(t.copyWith(deadline: () => d))),
        const SizedBox(height: 8),
        _date('Tentukan jam mulainya', t.fixedAt, true, (d) => _set(t.copyWith(fixedAt: () => d))),
        const SizedBox(height: 16),
        TextField(
          controller: _notes,
          minLines: 1,
          maxLines: 4,
          style: ui(16, color: c.ink),
          decoration: field(context, 'Catatan'),
        ),
        const SizedBox(height: 18),
        PillButton(
          null,
          edit ? 'Simpan perubahan' : 'Tambah tugas',
          _name.text.trim().isEmpty
              ? null
              : () {
                  final n = _notes.text.trim();
                  final v = t.copyWith(name: _name.text.trim(), notes: () => n.isEmpty ? null : n);
                  edit ? app.update(v) : app.add(v);
                  Navigator.pop(context);
                },
          filled: true,
          expand: true,
        ),
      ],
    );
  }
}

/* ================= blok jadwal ================= */
void showBlockSheet(BuildContext context, DateTime day, String id) => _sheet(context, (context) {
  final app = context.app, c = context.c, b = app.blocks(day).where((e) => e.id == id).firstOrNull;
  if (b == null) return const SizedBox(height: 60);
  final t = app.task(b.taskId);
  void shift(int s, int e) {
    if (s >= 0 && e <= 1440 && e - s >= 10) app.move(day, b, s, e);
  }

  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(b.title, style: ui(25, w: 720, color: c.ink, ls: -.6, h: 1.15)),
      const SizedBox(height: 4),
      Text(
        '${relativeDay(day, app.now)}, ${clock(b.start)} sampai ${clock(b.end)}, ${span(b.minutes)}',
        style: ui(16, w: 560, color: c.soft),
      ),
      if (b.reason.isNotEmpty) ...[const SizedBox(height: 12), Text(b.reason, style: ui(16, color: c.ink, h: 1.5))],
      if ((t?.notes ?? '').isNotEmpty) ...[
        const SizedBox(height: 8),
        Text(t!.notes!, style: ui(16, color: c.soft, h: 1.5)),
      ],
      const SizedBox(height: 18),
      _Stepper('Mulai', clock(b.start), () => shift(b.start - 15, b.end - 15), () => shift(b.start + 15, b.end + 15)),
      const SizedBox(height: 8),
      _Stepper('Lama', span(b.minutes), () => shift(b.start, b.end - 15), () => shift(b.start, b.end + 15)),
      const SizedBox(height: 16),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          if (b.isTask)
            PillButton(b.done ? Icons.undo_rounded : Icons.check_rounded, b.done ? 'Belum selesai' : 'Selesai', () {
              app.toggleBlock(day, b);
              Navigator.pop(context);
            }, filled: true),
          if (b.isTask && !b.done)
            PillButton(Icons.timer_outlined, 'Mulai fokus', () {
              Navigator.pop(context);
              Navigator.push(context, FocusRoute(day, b));
            }),
          PillButton(
            b.locked ? Icons.lock_open_rounded : Icons.lock_rounded,
            b.locked ? 'Buka kunci' : 'Kunci di jam ini',
            () => app.toggleLock(day, b),
          ),
          if (t != null)
            PillButton(Icons.edit_rounded, 'Ubah tugas', () {
              Navigator.pop(context);
              showTaskSheet(context, task: t);
            }),
          PillButton(Icons.remove_circle_outline_rounded, 'Keluarkan', () {
            app.removeBlock(day, b);
            Navigator.pop(context);
          }),
        ],
      ),
    ],
  );
});

class _Stepper extends StatelessWidget {
  const _Stepper(this.label, this.value, this.less, this.more);
  final String label, value;
  final VoidCallback less, more;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 4, 6, 4),
      decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(20)),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: ui(16, w: 560, color: c.ink)),
          ),
          IconButton(onPressed: less, tooltip: '$label dikurangi', icon: const Icon(Icons.remove_rounded)),
          SizedBox(
            width: 128,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(value, style: ui(16, w: 680, color: c.ink)),
            ),
          ),
          IconButton(onPressed: more, tooltip: '$label ditambah', icon: const Icon(Icons.add_rounded)),
        ],
      ),
    );
  }
}

/* ================= pengaturan ================= */
void showSettingsSheet(BuildContext context) => _sheet(context, (_) => const _Settings());

class _Settings extends StatefulWidget {
  const _Settings();

  @override
  State<_Settings> createState() => _SettingsState();
}

class _SettingsState extends State<_Settings> {
  late final _key = TextEditingController(text: context.readApp.apiKey);
  late final _notes = TextEditingController(text: context.readApp.prefs.notes);
  bool _show = false;

  @override
  void dispose() {
    _key.dispose();
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app, p = app.prefs, c = context.c, set = app.setPrefs;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Pengaturan', style: ui(25, w: 720, color: c.ink, ls: -.6)),
        const _Label('Jam kerja'),
        _Stepper(
          'Mulai',
          clock(p.start),
          () => p.start >= 30 ? set(p.copyWith(start: p.start - 30)) : null,
          () => p.start + 90 <= p.end ? set(p.copyWith(start: p.start + 30)) : null,
        ),
        const SizedBox(height: 8),
        _Stepper(
          'Selesai',
          clock(p.end),
          () => p.end - 90 >= p.start ? set(p.copyWith(end: p.end - 30)) : null,
          () => p.end <= 1380 ? set(p.copyWith(end: p.end + 30)) : null,
        ),
        const _Label('Istirahat'),
        _Stepper(
          'Mulai',
          clock(p.breakStart),
          () => p.breakStart >= 15 ? set(p.copyWith(breakStart: p.breakStart - 15)) : null,
          () => p.breakStart <= 1320 ? set(p.copyWith(breakStart: p.breakStart + 15)) : null,
        ),
        const SizedBox(height: 8),
        _Stepper(
          'Lama',
          p.breakMinutes == 0 ? 'Tanpa' : span(p.breakMinutes),
          () => p.breakMinutes >= 15 ? set(p.copyWith(breakMinutes: p.breakMinutes - 15)) : null,
          () => p.breakMinutes <= 105 ? set(p.copyWith(breakMinutes: p.breakMinutes + 15)) : null,
        ),
        const _Label('Paling segar di waktu'),
        Segmented(
          items: {for (final k in Peak.values) k: k.label},
          value: p.peak,
          onChanged: (v) => set(p.copyWith(peak: v)),
        ),
        const _Label('Hari kerja'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 1; i <= 7; i++)
              _Choice(dayNames[i - 1].substring(0, 3), p.days.contains(i), () {
                final d = {...p.days};
                d.contains(i) ? d.remove(i) : d.add(i);
                if (d.isNotEmpty) set(p.copyWith(days: d));
              }),
          ],
        ),
        const _Label('Warna panel'),
        Segmented(
          items: const {ThemeMode.system: 'Ikut HP', ThemeMode.light: 'Terang', ThemeMode.dark: 'Gelap'},
          value: app.mode,
          onChanged: app.setMode,
        ),
        _Label('Gemini', value: app.hasAi ? 'Aktif' : 'Tidak dipakai'),
        Text(
          'Tanpa kunci pun jadwalnya tetap bisa disusun. Dengan kunci Gemini, AI ikut membaca catatanmu dan memilih urutannya. Kuncinya gratis dibuat di aistudio.google.com dan hanya disimpan di perangkat ini.',
          style: ui(15, color: c.soft, h: 1.5),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _key,
          obscureText: !_show,
          autocorrect: false,
          enableSuggestions: false,
          style: ui(16, color: c.ink),
          onChanged: app.setApiKey,
          decoration: field(
            context,
            'Tempel kunci Gemini',
            suffix: IconButton(
              tooltip: _show ? 'Sembunyikan kunci' : 'Tampilkan kunci',
              onPressed: () => setState(() => _show = !_show),
              icon: Icon(_show ? Icons.visibility_off_rounded : Icons.visibility_rounded, color: c.soft),
            ),
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _notes,
          minLines: 2,
          maxLines: 5,
          style: ui(16, color: c.ink),
          onChanged: (v) => set(p.copyWith(notes: v)),
          decoration: field(context, 'Catatan untuk AI, misalnya: jangan ada rapat hari Jumat'),
        ),
      ],
    );
  }
}

/// Jadwal satu hari sebagai teks, untuk ditempel ke chat.
Future<void> copyDay(BuildContext context, DateTime day) async {
  final app = context.readApp, m = ScaffoldMessenger.of(context);
  await Clipboard.setData(
    ClipboardData(
      text: [
        'Jadwal ${longDate(day)}',
        for (final Block b in app.blocks(day)) '${clock(b.start)} sampai ${clock(b.end)}  ${b.title}',
      ].join('\n'),
    ),
  );
  toast(m, 'Jadwal tersalin');
}

void toast(ScaffoldMessengerState m, String text, {String? action, VoidCallback? onAction}) => m
  ..hideCurrentSnackBar()
  ..showSnackBar(
    SnackBar(
      content: Text(text, style: ui(15, w: 560)),
      behavior: SnackBarBehavior.floating,
      margin: MediaQuery.sizeOf(m.context).width < 980 ? const EdgeInsets.fromLTRB(16, 0, 16, 108) : null,
      width: MediaQuery.sizeOf(m.context).width < 980 ? null : 480,
      duration: const Duration(seconds: 5),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      action: action == null ? null : SnackBarAction(label: action, onPressed: onAction!),
    ),
  );
