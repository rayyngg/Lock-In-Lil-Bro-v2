import 'package:flutter_test/flutter_test.dart';

import 'package:lock_in_lil_bro/models/focus_session_reward.dart';
import 'package:lock_in_lil_bro/models/reward_response.dart';
import 'package:lock_in_lil_bro/models/task_completion_reward.dart';

void main() {
  test('task and focus rewards accept both RPC shapes and numeric strings', () {
    final row = {
      'id': 'example',
      'due_date': '2026-12-19',
      'started_at': '2026-12-19',
      'credits_awarded': '8',
      'total_credits': 20.5,
    };
    final task = TaskCompletionReward.fromMap(firstRpcRow([row]));
    final focus = FocusSessionReward.fromMap(firstRpcRow(row));
    expect([task.creditsAwarded, focus.creditsAwarded], everyElement(8));
    expect([task.totalCredits, focus.totalCredits], everyElement(20));
    expect(parseCredits(null), 0);
    expect(parseCredits('invalid'), 0);
    expect(() => firstRpcRow([]), throwsException);
  });
}
