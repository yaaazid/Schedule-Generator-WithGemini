enum Priority {
  high('Tinggi', 3),
  medium('Sedang', 2),
  low('Rendah', 1);

  const Priority(this.label, this.weight);
  final String label;
  final int weight;
}

enum TaskCategory {
  work('Pekerjaan'),
  meeting('Rapat'),
  study('Belajar'),
  personal('Pribadi'),
  health('Kesehatan'),
  other('Lainnya');

  const TaskCategory(this.label);
  final String label;

  /// Butuh pikiran segar, jadi didahulukan di jam puncak.
  bool get needsFocus => this == work || this == study;
}

/// Nama kolom JSON sama dengan versi lama, jadi tugas yang sudah tersimpan tetap terbaca.
class Task {
  const Task({
    required this.id,
    required this.name,
    required this.minutes,
    this.priority = Priority.medium,
    this.category = TaskCategory.other,
    this.deadline,
    this.fixedAt,
    this.notes,
    this.done = false,
    required this.createdAt,
  });

  final String id, name;
  final int minutes;
  final Priority priority;
  final TaskCategory category;
  final DateTime? deadline;

  /// Waktu yang sudah pasti, misalnya rapat besok jam 10.
  final DateTime? fixedAt;
  final String? notes;
  final bool done;
  final DateTime createdAt;

  Task copyWith({
    String? name,
    int? minutes,
    Priority? priority,
    TaskCategory? category,
    DateTime? Function()? deadline,
    DateTime? Function()? fixedAt,
    String? Function()? notes,
    bool? done,
  }) => Task(
    id: id,
    name: name ?? this.name,
    minutes: minutes ?? this.minutes,
    priority: priority ?? this.priority,
    category: category ?? this.category,
    deadline: deadline == null ? this.deadline : deadline(),
    fixedAt: fixedAt == null ? this.fixedAt : fixedAt(),
    notes: notes == null ? this.notes : notes(),
    done: done ?? this.done,
    createdAt: createdAt,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'durationMinutes': minutes,
    'priority': priority.name,
    'category': category.name,
    'deadline': deadline?.toIso8601String(),
    'fixedAt': fixedAt?.toIso8601String(),
    'notes': notes,
    'isCompleted': done,
    'createdAt': createdAt.toIso8601String(),
  };

  factory Task.fromJson(Map<String, dynamic> j) => Task(
    id: j['id'] as String,
    name: j['name'] as String,
    minutes: (j['durationMinutes'] as num).toInt(),
    priority: Priority.values.asNameMap()[j['priority']] ?? Priority.medium,
    category: TaskCategory.values.asNameMap()[j['category']] ?? TaskCategory.other,
    deadline: DateTime.tryParse(j['deadline'] as String? ?? ''),
    fixedAt: DateTime.tryParse(j['fixedAt'] as String? ?? ''),
    notes: j['notes'] as String?,
    done: j['isCompleted'] as bool? ?? false,
    createdAt: DateTime.tryParse(j['createdAt'] as String? ?? '') ?? DateTime(2026),
  );
}
