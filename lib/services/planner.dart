import 'dart:math';

import '../core/dates.dart';
import '../models/block.dart';
import '../models/prefs.dart';
import '../models/task.dart';

class PlanResult {
  const PlanResult(this.days, this.leftovers);
  final Map<DateTime, List<Block>> days;

  /// Tugas yang belum kebagian waktu, dengan sisa menitnya.
  final Map<Task, int> leftovers;
}

class _Session {
  _Session(this.task, this.minutes, this.part, this.parts);
  final Task task;
  final int minutes, part, parts;
}

/// Menyusun jadwal tanpa internet. Aturannya: yang mendesak dan penting didahulukan, yang butuh fokus
/// ditaruh dekat jam puncak, tugas panjang dipecah, dan selalu ada jeda sesudahnya.
class Planner {
  Planner(this.prefs, {required this.now, String Function()? newId}) : _newId = newId ?? _counter();

  final WorkPrefs prefs;
  final DateTime now;
  final String Function() _newId;

  static const step = 5, longest = 90;

  static String Function() _counter() {
    var n = 0;
    final seed = DateTime.now().microsecondsSinceEpoch;
    return () => '$seed-${n++}';
  }

  static int up(int m) => (m / step).ceil() * step;

  /// [tasks] berisi sisa menit yang masih harus dijadwalkan. [kept] adalah blok yang tidak boleh dipindah.
  PlanResult plan(List<DateTime> days, Map<Task, int> tasks, {Map<DateTime, List<Block>> kept = const {}}) {
    final out = {
          for (final d in days) d: <Block>[...?kept[d]],
        },
        left = <Task, int>{};
    final sessions = <_Session>[];
    for (final e in tasks.entries) {
      final t = e.key, at = t.fixedAt;
      if (at != null) {
        final day = dateOnly(at);
        if (out.containsKey(day)) {
          final s = at.hour * 60 + at.minute;
          out[day]!.add(
            Block(
              id: _newId(),
              taskId: t.id,
              title: t.name,
              start: s,
              end: min(s + e.value, 1440),
              reason: 'Jamnya sudah ditentukan',
              locked: true,
            ),
          );
        } else {
          left[t] = e.value;
        }
        continue;
      }
      final parts = (e.value / longest).ceil(), each = up((e.value / parts).round());
      var rest = e.value;
      for (var i = 0; i < parts; i++) {
        final m = i == parts - 1 ? rest : min(each, rest);
        if (m > 0) sessions.add(_Session(t, m, i + 1, parts));
        rest -= m;
      }
    }
    final share = _spread(days, sessions, out);
    for (final d in days) {
      for (final s in _fillDay(d, share[d]!, out[d]!)) {
        left.update(s.task, (v) => v + s.minutes, ifAbsent: () => s.minutes);
      }
      out[d]!.sort((a, b) => a.start - b.start);
    }
    for (final s in share[null] ?? const <_Session>[]) {
      left.update(s.task, (v) => v + s.minutes, ifAbsent: () => s.minutes);
    }
    return PlanResult(out, left);
  }

  double _urgency(Task t, DateTime day) {
    var u = t.priority.weight * 100.0;
    if (t.deadline != null) {
      final d = dateOnly(t.deadline!).difference(day).inHours / 24;
      u += d < .6 ? 260 : (d < 1.6 ? 150 : (d < 3.6 ? 70 : 20));
    }
    return u;
  }

  /// Membagi sesi ke hari yang paling longgar, tidak melewati tenggatnya.
  Map<DateTime?, List<_Session>> _spread(List<DateTime> days, List<_Session> all, Map<DateTime, List<Block>> kept) {
    final share = <DateTime?, List<_Session>>{for (final d in days) d: [], null: []};
    if (days.length == 1) {
      share[days.single] = [...all];
      return share;
    }
    final room = {for (final d in days) d: _free(d, kept[d]!).fold(0, (n, s) => n + s.$2 - s.$1) * .84},
        load = {for (final d in days) d: 0.0};
    final order = [...all]
      ..sort((a, b) {
        final x = a.task.deadline, y = b.task.deadline;
        if (x != y) return x == null ? 1 : (y == null ? -1 : x.compareTo(y));
        return b.task.priority.weight - a.task.priority.weight;
      });
    for (final s in order) {
      final due = s.task.deadline == null ? null : dateOnly(s.task.deadline!);
      final open = [
        for (final d in days)
          if (load[d]! + s.minutes <= room[d]!) d,
      ];
      final inTime = [
        for (final d in open)
          if (due == null || !d.isAfter(due)) d,
      ];
      final pick = inTime.isNotEmpty ? inTime : open;
      if (pick.isEmpty) {
        share[null]!.add(s);
        continue;
      }
      double cost(DateTime d) =>
          load[d]! / max(1, room[d]!) +
          days.indexOf(d) * (s.task.priority == Priority.high ? .12 : .02) +
          share[d]!.where((o) => o.task.id == s.task.id).length * .5;
      final d = pick.reduce((a, b) => cost(b) < cost(a) ? b : a);
      share[d]!.add(s);
      load[d] = load[d]! + s.minutes + 10;
    }
    return share;
  }

  /// Rentang kosong di jam kerja, sudah dikurangi istirahat dan blok yang dikunci.
  List<(int, int)> _free(DateTime day, List<Block> fixed) {
    var from = prefs.start;
    if (dateKey(day) == dateKey(now)) from = max(from, up(now.hour * 60 + now.minute));
    if (day.isBefore(dateOnly(now)) || from >= prefs.end) return [];
    final busy = [
      for (final b in fixed) (b.start, b.end),
      if (prefs.breakMinutes > 0) (prefs.breakStart, prefs.breakStart + prefs.breakMinutes),
    ]..sort((a, b) => a.$1 - b.$1);
    final out = <(int, int)>[];
    var at = from;
    for (final (s, e) in busy) {
      if (s > at) out.add((at, min(s, prefs.end)));
      at = max(at, e);
      if (at >= prefs.end) break;
    }
    if (at < prefs.end) out.add((at, prefs.end));
    return [
      for (final s in out)
        if (s.$2 - s.$1 >= 10) s,
    ];
  }

  /// 0 sampai 1, tertinggi di jam puncak. Setelah makan siang selalu turun sebentar.
  double energy(int m) {
    final d = (m - prefs.peak.at) / 170, dip = (m - 13.5 * 60) / 50;
    return (exp(-d * d) - (prefs.peak == Peak.noon ? 0 : .3) * exp(-dip * dip)).clamp(0.0, 1.0);
  }

  List<_Session> _fillDay(DateTime day, List<_Session> todo, List<Block> out) {
    final free = _free(day, out), left = [...todo];
    String? last;
    // Kalau harinya longgar, gerak badan disimpan untuk penutup hari.
    final room = free.fold(0, (n, f) => n + f.$2 - f.$1), need = left.fold(0, (n, s) => n + s.minutes + 15);
    if (need <= room) {
      for (final s in [
        for (final s in left)
          if (s.task.category == TaskCategory.health && !(s.task.deadline != null && s.task.deadline!.hour < 20)) s,
      ]) {
        final (from, to) = free.last;
        if (to - from < s.minutes + 10) break;
        left.remove(s);
        out.add(_block(s, day, to - s.minutes));
        free[free.length - 1] = (from, to - s.minutes - 10);
      }
    }
    for (final (from, to) in free) {
      var at = from;
      while (left.isNotEmpty) {
        final fit = [
          for (final s in left)
            if (at + s.minutes <= to) s,
        ];
        if (fit.isEmpty) break;
        double score(_Session s) {
          final t = s.task, e = energy(at + s.minutes ~/ 2);
          var v = _urgency(t, day) + (t.category.needsFocus ? 130 : -60) * e * (.6 + t.priority.weight * .25);
          // gerak badan paling enak di ujung hari
          if (t.category == TaskCategory.health) v += at >= prefs.end - 120 ? 170 : -110;
          if (last == t.id) v -= 140;
          final due = t.deadline;
          if (due != null && dateKey(due) == dateKey(day)) {
            final slack = due.hour * 60 + due.minute - at - s.minutes;
            if (due.hour > 0 && slack < 150) v += 300;
          }
          return v;
        }

        final s = fit.reduce((a, b) => score(b) > score(a) ? b : a);
        left.remove(s);
        out.add(_block(s, day, at));
        last = s.task.id;
        at = up(at + s.minutes + (s.minutes >= 75 ? 15 : (s.minutes >= 30 ? 10 : 5)));
      }
    }
    if (prefs.breakMinutes > 0 && out.any((b) => b.isTask) && !out.any((b) => !b.isTask)) {
      final rest = Block(
        id: _newId(),
        title: 'Istirahat',
        kind: BlockKind.rest,
        start: prefs.breakStart,
        end: prefs.breakStart + prefs.breakMinutes,
      );
      final past = dateKey(day) == dateKey(now) && rest.end <= now.hour * 60 + now.minute;
      if (!past && !out.any(rest.overlaps)) out.add(rest);
    }
    return left;
  }

  Block _block(_Session s, DateTime day, int at) => Block(
    id: _newId(),
    taskId: s.task.id,
    title: s.parts > 1 ? '${s.task.name} (${s.part}/${s.parts})' : s.task.name,
    start: at,
    end: at + s.minutes,
    reason: _why(s, day, at),
  );

  String _why(_Session s, DateTime day, int at) {
    final t = s.task, due = t.deadline == null ? null : dateOnly(t.deadline!).difference(day).inHours / 24;
    if (due != null && due < 0) return 'Sudah lewat tenggat, jadi didahulukan';
    if (due != null && due < .6) return 'Tenggatnya hari ini';
    if (due != null && due < 1.6) return 'Tenggatnya besok';
    if (t.category.needsFocus && energy(at + s.minutes ~/ 2) > .6) return 'Butuh fokus, ditaruh di jam puncakmu';
    if (t.category == TaskCategory.health && at >= prefs.end - 120) return 'Enak untuk menutup hari';
    if (s.parts > 1) return 'Tugas panjang, dipecah supaya tidak lelah';
    if (t.priority == Priority.high) return 'Prioritas tinggi';
    if (!t.category.needsFocus && energy(at) < .35) return 'Lebih ringan, cocok saat tenaga turun';
    return 'Mengisi waktu yang kosong';
  }

  /// Dipakai setelah blok digeser: yang bertabrakan didorong ke bawah, yang dikunci atau selesai tetap di tempat.
  static List<Block> settle(List<Block> all, {String? first}) {
    final still = [
          for (final b in all)
            if (b.locked || b.done || b.id == first) b,
        ],
        move = [
          for (final b in all)
            if (!still.contains(b)) b,
        ]..sort((a, b) => a.start - b.start);
    final out = [...still];
    for (var b in move) {
      var again = true;
      while (again) {
        again = false;
        for (final o in out) {
          if (b.overlaps(o)) {
            b = b.copyWith(start: up(o.end), end: up(o.end) + b.minutes);
            again = true;
          }
        }
      }
      out.add(b);
    }
    return out..sort((a, b) => a.start - b.start);
  }
}
