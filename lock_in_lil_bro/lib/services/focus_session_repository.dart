import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:lock_in_lil_bro/models/focus_session.dart';
import 'package:lock_in_lil_bro/models/focus_session_reward.dart';
import 'package:lock_in_lil_bro/models/reward_response.dart';

class FocusSessionRepository {
  final SupabaseClient _client = Supabase.instance.client;

  Future<List<FocusSession>> fetchSessions() async {
    final rows = await _client
        .from('focus_sessions')
        .select()
        .order('started_at', ascending: false);

    return rows
        .map<FocusSession>(
          (row) => FocusSession.fromMap(Map<String, dynamic>.from(row)),
        )
        .toList();
  }

  Future<FocusSession> startSession() async {
    final userId = _client.auth.currentUser!.id;
    final now = DateTime.now().toUtc();

    final row = await _client
        .from('focus_sessions')
        .insert({
          'user_id': userId,
          'started_at': now.toIso8601String(),
          'duration_seconds': 0,
        })
        .select()
        .single();

    return FocusSession.fromMap(Map<String, dynamic>.from(row));
  }

  Future<FocusSessionReward> endSessionAndAward({
    required String sessionId,
    required Duration duration,
    required int disruptionCount,
  }) async {
    final response = await _client.rpc(
      'complete_focus_session_with_disruptions',
      params: {
        'p_session_id': sessionId,
        'p_duration_seconds': duration.inSeconds,
        'p_disruption_count': disruptionCount,
      },
    );

    return FocusSessionReward.fromMap(firstRpcRow(response));
  }
}
