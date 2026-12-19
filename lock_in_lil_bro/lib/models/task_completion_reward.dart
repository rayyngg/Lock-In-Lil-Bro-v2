import 'package:lock_in_lil_bro/models/task.dart';

class TaskCompletionReward {
  final Task task;
  final int creditsAwarded;
  final int totalCredits;

  const TaskCompletionReward({
    required this.task,
    required this.creditsAwarded,
    required this.totalCredits,
  });

  factory TaskCompletionReward.fromMap(Map<String, dynamic> map) {
    return TaskCompletionReward(
      task: Task.fromMap(map),
      creditsAwarded: _toInt(map['credits_awarded']),
      totalCredits: _toInt(map['total_credits']),
    );
  }

  static int _toInt(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString()) ?? 0;
  }
}
