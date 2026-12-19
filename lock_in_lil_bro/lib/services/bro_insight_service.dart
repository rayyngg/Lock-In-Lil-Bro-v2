import 'package:supabase_flutter/supabase_flutter.dart';

class BroInsightService {
  final SupabaseClient _supabase = Supabase.instance.client;

  Future<Map<String, dynamic>> fetchBroInsight({
    bool forceRefresh = false,
  }) async {
    final user = _supabase.auth.currentUser;

    if (user == null) {
      throw Exception('You must be logged in to view Bro insights.');
    }

    final response = await _supabase.functions.invoke(
      'generate-bro-insight',
      body: <String, dynamic>{'force_refresh': forceRefresh},
    );

    final data = response.data;

    if (data is! Map) {
      throw Exception('Invalid Bro insight response: $data');
    }

    final result = data is Map<String, dynamic>
        ? data
        : Map<String, dynamic>.from(data);
    if (result['error'] != null) {
      throw Exception(result['error']);
    }
    return result;
  }
}
