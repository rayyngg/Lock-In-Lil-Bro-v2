import 'package:lock_in_lil_bro/models/reward_response.dart';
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
      creditsAwarded: parseCredits(map['credits_awarded']),
      totalCredits: parseCredits(map['total_credits']),
    );
  }
}
