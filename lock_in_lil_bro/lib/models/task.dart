enum TaskImportance { low, medium, high }

class Task {
  final String? id;
  final String name;
  final DateTime dueDate;
  final TaskImportance importance;
  final Duration estimatedDuration;
  bool isCompleted;
  final DateTime? createdAt;
  final DateTime? completedAt;
  final int broCoinsAwarded;

  Task({
    this.id,
    required this.name,
    required this.dueDate,
    required this.importance,
    required this.estimatedDuration,
    this.isCompleted = false,
    this.createdAt,
    this.completedAt,
    this.broCoinsAwarded = 0,
  });

  Task copyWith({
    String? id,
    String? name,
    DateTime? dueDate,
    TaskImportance? importance,
    Duration? estimatedDuration,
    bool? isCompleted,
    DateTime? createdAt,
    DateTime? completedAt,
    int? broCoinsAwarded,
  }) {
    return Task(
      id: id ?? this.id,
      name: name ?? this.name,
      dueDate: dueDate ?? this.dueDate,
      importance: importance ?? this.importance,
      estimatedDuration: estimatedDuration ?? this.estimatedDuration,
      isCompleted: isCompleted ?? this.isCompleted,
      createdAt: createdAt ?? this.createdAt,
      completedAt: completedAt ?? this.completedAt,
      broCoinsAwarded: broCoinsAwarded ?? this.broCoinsAwarded,
    );
  }

  String get importanceLabel {
    switch (importance) {
      case TaskImportance.low:
        return 'Low';
      case TaskImportance.medium:
        return 'Medium';
      case TaskImportance.high:
        return 'High';
    }
  }

  String get estimatedLabel {
    final totalMinutes = estimatedDuration.inMinutes;

    if (totalMinutes < 60) {
      return '${totalMinutes}m';
    }

    if (totalMinutes % 60 == 0) {
      return '${totalMinutes ~/ 60}h';
    }

    final hours = totalMinutes ~/ 60;
    final minutes = totalMinutes % 60;

    return '${hours}h ${minutes}m';
  }

  String get dueDateLabel {
    return '${dueDate.month}/${dueDate.day}/${dueDate.year}';
  }

  String get dueTimeLabel {
    final hour = dueDate.hour == 0
        ? 12
        : dueDate.hour > 12
            ? dueDate.hour - 12
            : dueDate.hour;

    final minute = dueDate.minute.toString().padLeft(2, '0');
    final period = dueDate.hour >= 12 ? 'PM' : 'AM';

    return '$hour:$minute $period';
  }

  static String _dateTime(DateTime date) {
    return date.toUtc().toIso8601String();
  }

  static TaskImportance _parseImportance(dynamic value) {
    final normalized = value?.toString().trim().toLowerCase();

    switch (normalized) {
      case 'low':
        return TaskImportance.low;
      case 'high':
        return TaskImportance.high;
      case 'medium':
      default:
        return TaskImportance.medium;
    }
  }

  static DateTime? _parseNullableDateTime(dynamic value) {
    if (value == null) {
      return null;
    }

    final text = value.toString().trim();

    if (text.isEmpty) {
      return null;
    }

    return DateTime.parse(text).toLocal();
  }

  static int _parseEstimatedMinutes(dynamic value) {
    if (value == null) {
      return 30;
    }

    if (value is int) {
      return value;
    }

    if (value is num) {
      return value.round();
    }

    return int.tryParse(value.toString()) ?? 30;
  }

  Map<String, dynamic> toInsertMap(String userId) {
    return {
      'user_id': userId,
      'name': name,
      'due_date': _dateTime(dueDate),
      'importance': importance.name,
      'estimated_minutes': estimatedDuration.inMinutes,
      'is_completed': isCompleted,
      'bro_coins_awarded': broCoinsAwarded,
    };
  }

  factory Task.fromMap(Map<String, dynamic> map) {
    return Task(
      id: map['id']?.toString(),
      name: map['name']?.toString() ?? 'Untitled task',
      dueDate: DateTime.parse(map['due_date'].toString()).toLocal(),
      importance: _parseImportance(map['importance']),
      estimatedDuration: Duration(
        minutes: _parseEstimatedMinutes(map['estimated_minutes']),
      ),
      createdAt: _parseNullableDateTime(map['created_at']),
      completedAt: _parseNullableDateTime(map['completed_at']),
      isCompleted: map['is_completed'] as bool? ?? false,
      broCoinsAwarded: map['bro_coins_awarded'] as int? ?? 0,
    );
  }
}
