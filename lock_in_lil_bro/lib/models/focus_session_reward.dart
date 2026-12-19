import 'package:lock_in_lil_bro/models/focus_session.dart';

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
