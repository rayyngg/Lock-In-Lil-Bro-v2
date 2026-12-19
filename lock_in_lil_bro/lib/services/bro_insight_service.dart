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
      body: <String, dynamic>{
        'force_refresh': forceRefresh,
      },
    );

    final data = response.data;

    if (data is Map<String, dynamic>) {
      if (data['error'] != null) {
        throw Exception(data['error']);
      }

      return data;
    }

    if (data is Map) {
      final mappedData = Map<String, dynamic>.from(data);

      if (mappedData['error'] != null) {
        throw Exception(mappedData['error']);
      }

      return mappedData;
    }

    throw Exception('Invalid Bro insight response: $data');
  }
}
