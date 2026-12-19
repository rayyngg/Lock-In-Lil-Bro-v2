import 'package:lock_in_lil_bro/models/date_labels.dart';

enum TaskImportance {
  low('Low', 1),
  medium('Medium', 2),
  high('High', 3);

  const TaskImportance(this.label, this.score);
  final String label;
  final int score;

  static TaskImportance parse(Object? value) =>
      switch (value?.toString().trim().toLowerCase()) {
        'low' => low,
        'high' => high,
        _ => medium,
      };
}

class Task {
  final String? id;
  final String name;
  final DateTime dueDate;
  final TaskImportance importance;
  final Duration estimatedDuration;
  final bool isCompleted;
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

  String get importanceLabel => importance.label;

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

  String get dueDateLabel => dueDate.shortDate;
  String get dueTimeLabel => dueDate.clockTime;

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

  static int parseEstimatedMinutes(dynamic value) {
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
      'due_date': dueDate.toUtc().toIso8601String(),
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
      importance: TaskImportance.parse(map['importance']),
      estimatedDuration: Duration(
        minutes: parseEstimatedMinutes(map['estimated_minutes']),
      ),
      createdAt: _parseNullableDateTime(map['created_at']),
      completedAt: _parseNullableDateTime(map['completed_at']),
      isCompleted: map['is_completed'] as bool? ?? false,
      broCoinsAwarded: map['bro_coins_awarded'] as int? ?? 0,
    );
  }
}
