import 'package:lock_in_lil_bro/models/focus_session.dart';
import 'package:lock_in_lil_bro/models/reward_response.dart';

class FocusSessionReward {
  final FocusSession session;
  final int creditsAwarded;
  final int totalCredits;

  const FocusSessionReward({
    required this.session,
    required this.creditsAwarded,
    required this.totalCredits,
  });

  factory FocusSessionReward.fromMap(Map<String, dynamic> map) {
    return FocusSessionReward(
      session: FocusSession.fromMap(map),
      creditsAwarded: parseCredits(map['credits_awarded']),
      totalCredits: parseCredits(map['total_credits']),
    );
  }
}
