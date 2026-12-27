import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/dates.dart';
import '../models/block.dart';
import '../models/prefs.dart';
import '../models/task.dart';
import 'gemini.dart';
import 'planner.dart';
import 'quick_add.dart';

/// Tugas, jadwal, dan pengaturan. Semuanya disimpan di perangkat setiap kali berubah.
class AppState extends ChangeNotifier {
  AppState(this._p, {DateTime Function()? clock}) : _clock = clock ?? DateTime.now {
    _tasks = [for (final e in _list('tasks')) Task.fromJson(e)];
    prefs = WorkPrefs.fromJson(_map('work_preferences'));
    for (final e in _map('plans').entries) {
      _plans[e.key] = [for (final b in e.value as List) Block.fromJson(b as Map<String, dynamic>)];
    }
    mode = ThemeMode.values[_p.getInt('mode') ?? 0];
    day = dateOnly(now);
  }

  static Future<AppState> load() async => AppState(await SharedPreferences.getInstance());

  final SharedPreferences _p;
  final DateTime Function() _clock;
  late List<Task> _tasks;
  final Map<String, List<Block>> _plans = {};
  late WorkPrefs prefs;
  late ThemeMode mode;

  /// Hari yang sedang dibuka.
  late DateTime day;
  bool busy = false;

  /// Naik setiap kali jadwal disusun, supaya layar memainkan animasi masuknya.
  int generation = 0;
  Map<Task, int> leftovers = const {};
  String summary = '';

  /// Alasan kenapa AI tidak jadi dipakai, kalau ada.
  String? notice;
  (Map<String, List<Block>>, List<Task>)? _undo;
  int _n = 0;

  DateTime get now => _clock();
  List<Task> get tasks => List.unmodifiable(_tasks);
  List<Task> get open => [
    for (final t in _tasks)
      if (!t.done) t,
  ];
  Task? task(String? id) => _tasks.where((t) => t.id == id).firstOrNull;
  List<Block> blocks(DateTime d) => _plans[dateKey(d)] ?? const [];
  String get apiKey => _p.getString('api_key') ?? '';
  bool get hasAi => apiKey.isNotEmpty;
  bool get canUndo => _undo != null;

  /// Menit tugas yang sudah punya tempat di jadwal.
  int scheduled(Task t) =>
      _plans.values.expand((e) => e).where((b) => b.taskId == t.id).fold(0, (n, b) => n + b.minutes);
  int remaining(Task t) => (t.minutes - scheduled(t)).clamp(0, 1440);

  Iterable<Map<String, dynamic>> _list(String k) {
    try {
      return (jsonDecode(_p.getString(k) ?? '[]') as List).cast<Map<String, dynamic>>();
    } on Object {
      return const [];
    }
  }

  Map<String, dynamic> _map(String k) {
    try {
      return jsonDecode(_p.getString(k) ?? '{}') as Map<String, dynamic>;
    } on Object {
      return const {};
    }
  }

  void _save() {
    _p.setString('tasks', jsonEncode([for (final t in _tasks) t.toJson()]));
    // jadwal lebih dari dua bulan lalu tidak disimpan lagi
    final old = dateKey(addDays(now, -60));
    _plans.removeWhere((k, v) => v.isEmpty || k.compareTo(old) < 0);
    _p.setString(
      'plans',
      jsonEncode({
        for (final e in _plans.entries) e.key: [for (final b in e.value) b.toJson()],
      }),
    );
    notifyListeners();
  }

  void _remember() => _undo = (
    {
      for (final e in _plans.entries) e.key: [...e.value],
    },
    [..._tasks],
  );

  void undo() {
    if (_undo == null) return;
    _plans
      ..clear()
      ..addAll(_undo!.$1);
    _tasks = _undo!.$2;
    _undo = null;
    leftovers = const {};
    _save();
  }

  /* ---------- tugas ---------- */
  String newId() => '${now.microsecondsSinceEpoch}-${_n++}';

  void add(Task t) {
    _tasks.add(t);
    _save();
  }

  void addAll(Iterable<String> lines) {
    for (final l in lines) {
      final q = QuickAdd.parse(l, now);
      if (q != null) _tasks.add(q.toTask(newId(), now));
    }
    _save();
  }

  void update(Task t) {
    final i = _tasks.indexWhere((e) => e.id == t.id);
    if (i < 0) return;
    final old = _tasks[i];
    _tasks[i] = t;
    if (old.name != t.name) {
      for (final k in _plans.keys) {
        _plans[k] = [
          for (final b in _plans[k]!) b.taskId == t.id ? b.copyWith(title: b.title.replaceFirst(old.name, t.name)) : b,
        ];
      }
    }
    _save();
  }

  void remove(Task t) {
    _remember();
    _tasks.removeWhere((e) => e.id == t.id);
    for (final k in _plans.keys) {
      _plans[k] = [
        for (final b in _plans[k]!)
          if (b.taskId != t.id) b,
      ];
    }
    _save();
  }

  void toggleTask(Task t) {
    final done = !t.done;
    _tasks[_tasks.indexWhere((e) => e.id == t.id)] = t.copyWith(done: done);
    for (final k in _plans.keys) {
      _plans[k] = [for (final b in _plans[k]!) b.taskId == t.id ? b.copyWith(done: done) : b];
    }
    _save();
  }

  void clearDone() {
    _remember();
    _tasks.removeWhere((t) => t.done);
    _save();
  }

  /* ---------- jadwal ---------- */
  void openDay(DateTime d) {
    day = dateOnly(d);
    notifyListeners();
  }

  void toggleBlock(DateTime d, Block b) {
    _replace(d, b.copyWith(done: !b.done));
    final t = task(b.taskId);
    if (t != null) {
      // tugas selesai kalau semua bagiannya sudah dicentang
      final all = _plans.values.expand((e) => e).where((e) => e.taskId == t.id);
      final done = all.every((e) => e.done) && remaining(t) == 0;
      _tasks[_tasks.indexOf(t)] = t.copyWith(done: done);
    }
    _save();
  }

  void _replace(DateTime d, Block b) =>
      _plans[dateKey(d)] = [for (final e in blocks(d)) e.id == b.id ? b : e]..sort((x, y) => x.start - y.start);

  void toggleLock(DateTime d, Block b) {
    _replace(d, b.copyWith(locked: !b.locked));
    _save();
  }

  void move(DateTime d, Block b, int start, int end) {
    _remember();
    _replace(d, b.copyWith(start: start, end: end));
    _plans[dateKey(d)] = Planner.settle(blocks(d), first: b.id);
    _save();
  }

  void removeBlock(DateTime d, Block b) {
    _remember();
    _plans[dateKey(d)] = [
      for (final e in blocks(d))
        if (e.id != b.id) e,
    ];
    _save();
  }

  /// Menyusun ulang [days]. Blok yang selesai, dikunci, atau sudah lewat dibiarkan.
  Future<void> generate(List<DateTime> days, {bool ai = true}) async {
    if (busy) return;
    _remember();
    final minute = now.hour * 60 + now.minute, today = dateKey(now), kept = <DateTime, List<Block>>{};
    for (final d in days) {
      kept[d] = [
        for (final b in blocks(d))
          if (b.done || b.locked || (dateKey(d) == today && b.isTask && b.start < minute && b.end > minute)) b,
      ];
    }
    final fixed = {for (final e in kept.entries) dateKey(e.key): e.value};
    int taken(Task t) => [
      for (final e in _plans.entries)
        ...(fixed[e.key] ?? (e.key.compareTo(today) < 0 ? e.value.where((b) => b.done) : e.value)),
    ].where((b) => b.taskId == t.id).fold(0, (n, b) => n + b.minutes);
    final need = {
      for (final t in open)
        if (t.minutes - taken(t) >= 5) t: t.minutes - taken(t),
    };
    // janji di hari lain langsung ditaruh di harinya, meskipun hari itu tidak sedang disusun
    final asked = {for (final d in days) dateKey(d)};
    for (final t in need.keys.toList()) {
      final at = t.fixedAt;
      if (at == null || asked.contains(dateKey(at)) || dateKey(at).compareTo(today) < 0) continue;
      final s = at.hour * 60 + at.minute;
      final b = Block(
        id: newId(),
        taskId: t.id,
        title: t.name,
        start: s,
        end: (s + need.remove(t)!).clamp(s + 5, 1440),
        reason: 'Jamnya sudah ditentukan',
        locked: true,
      );
      _plans[dateKey(at)] = Planner.settle([...blocks(at), b], first: b.id);
    }
    final planner = Planner(prefs, now: now);
    late PlanResult r;
    summary = '';
    notice = null;
    if (ai && hasAi && need.isNotEmpty) {
      busy = true;
      notifyListeners();
      try {
        final (plan, text) = await Gemini(apiKey).plan(planner, days, need, kept);
        r = plan;
        summary = text;
      } on GeminiException catch (e) {
        notice = '${e.message}. Jadwalnya disusun tanpa AI.';
        r = planner.plan(days, need, kept: kept);
      } finally {
        busy = false;
      }
    } else {
      r = planner.plan(days, need, kept: kept);
    }
    for (final e in r.days.entries) {
      _plans[dateKey(e.key)] = e.value;
    }
    leftovers = r.leftovers;
    generation++;
    _save();
  }

  List<DateTime> weekFrom(DateTime d) {
    final monday = addDays(dateOnly(d), 1 - d.weekday);
    return [for (var i = 0; i < 7; i++) addDays(monday, i)];
  }

  /* ---------- pengaturan ---------- */
  void setPrefs(WorkPrefs p) {
    prefs = p;
    _p.setString('work_preferences', jsonEncode(p.toJson()));
    notifyListeners();
  }

  void setMode(ThemeMode m) {
    mode = m;
    _p.setInt('mode', m.index);
    notifyListeners();
  }

  void setApiKey(String k) {
    k.trim().isEmpty ? _p.remove('api_key') : _p.setString('api_key', k.trim());
    notifyListeners();
  }

  void tick() => notifyListeners();
}
