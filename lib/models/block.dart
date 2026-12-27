enum BlockKind { task, rest }

/// Satu potong waktu di jadwal. Waktu dalam menit sejak tengah malam.
class Block {
  const Block({
    required this.id,
    this.taskId,
    required this.title,
    this.reason = '',
    this.kind = BlockKind.task,
    required this.start,
    required this.end,
    this.done = false,
    this.locked = false,
  });

  final String id;
  final String? taskId;
  final String title;

  /// Kenapa ditaruh di jam ini.
  final String reason;
  final BlockKind kind;
  final int start, end;
  final bool done;

  /// Dikunci pengguna: tidak dipindah saat jadwal disusun ulang.
  final bool locked;

  int get minutes => end - start;
  bool get isTask => kind == BlockKind.task;
  bool overlaps(Block o) => start < o.end && o.start < end;

  Block copyWith({String? title, String? reason, int? start, int? end, bool? done, bool? locked}) => Block(
    id: id,
    taskId: taskId,
    title: title ?? this.title,
    reason: reason ?? this.reason,
    kind: kind,
    start: start ?? this.start,
    end: end ?? this.end,
    done: done ?? this.done,
    locked: locked ?? this.locked,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'taskId': taskId,
    'title': title,
    'reason': reason,
    'kind': kind.name,
    'start': start,
    'end': end,
    'done': done,
    'locked': locked,
  };

  factory Block.fromJson(Map<String, dynamic> j) => Block(
    id: j['id'] as String,
    taskId: j['taskId'] as String?,
    title: j['title'] as String,
    reason: j['reason'] as String? ?? '',
    kind: BlockKind.values.asNameMap()[j['kind']] ?? BlockKind.task,
    start: j['start'] as int,
    end: j['end'] as int,
    done: j['done'] as bool? ?? false,
    locked: j['locked'] as bool? ?? false,
  );
}
