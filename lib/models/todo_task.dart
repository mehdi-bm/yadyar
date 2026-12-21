enum TodoPriority {
  low(0, 'کم'),
  normal(1, 'معمولی'),
  high(2, 'زیاد');

  const TodoPriority(this.value, this.label);

  final int value;
  final String label;
}

class TodoTask {
  const TodoTask({
    this.id,
    required this.title,
    this.description = '',
    this.priority = TodoPriority.normal,
    this.dueDate,
    this.isCompleted = false,
  });

  final int? id;
  final String title;
  final String description;
  final TodoPriority priority;
  final DateTime? dueDate;
  final bool isCompleted;

  Map<String, Object?> get editableFields => {
    'title': title,
    'description': description,
    'priority': priority.value,
    'dueDate': dueDate?.toIso8601String(),
  };

  factory TodoTask.fromMap(Map<String, Object?> row) => TodoTask(
    id: row['id'] as int,
    title: row['title'] as String,
    description: row['description'] as String,
    priority: TodoPriority.values.firstWhere(
      (priority) => priority.value == row['priority'],
      orElse: () => TodoPriority.normal,
    ),
    dueDate: DateTime.tryParse(row['dueDate'] as String? ?? ''),
    isCompleted: row['isCompleted'] == 1,
  );
}
