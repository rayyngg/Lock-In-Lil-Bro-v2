import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:lock_in_lil_bro/models/focus_session.dart';
import 'package:lock_in_lil_bro/models/focus_session_reward.dart';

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
  }) async {
    final response = await _client.rpc(
      'complete_focus_session_and_award',
      params: {
        'p_session_id': sessionId,
        'p_duration_seconds': duration.inSeconds,
      },
    );

    final row = _firstRpcRow(response);

    return FocusSessionReward.fromMap(row);
  }

  Map<String, dynamic> _firstRpcRow(dynamic response) {
    if (response is List && response.isNotEmpty) {
      return Map<String, dynamic>.from(response.first as Map);
    }

    if (response is Map) {
      return Map<String, dynamic>.from(response);
    }

    throw Exception('Unexpected RPC response: $response');
  }
}
