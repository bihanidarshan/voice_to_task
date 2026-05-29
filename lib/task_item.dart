class TaskItem {
  const TaskItem({
    required this.title,
    required this.description,
    required this.dueDate,
    required this.dueTime,
    required this.category,
    required this.priority,
    required this.isRecurring,
    required this.recurringPattern,
    required this.confidence,
  });

  final String title;
  final String? description;
  final String? dueDate;
  final String? dueTime;
  final String category;
  final String priority;
  final bool isRecurring;
  final String? recurringPattern;
  final double confidence;

  Map<String, Object?> toJson() {
    return {
      'title': title,
      'description': description,
      'due_date': dueDate,
      'due_time': dueTime,
      'category': category,
      'priority': priority,
      'is_recurring': isRecurring,
      'recurring_pattern': recurringPattern,
      'confidence': double.parse(confidence.toStringAsFixed(2)),
    };
  }
}
