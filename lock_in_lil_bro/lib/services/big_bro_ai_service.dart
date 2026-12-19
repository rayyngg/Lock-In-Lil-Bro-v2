import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:lock_in_lil_bro/models/date_labels.dart';

class BigBroAiService {
  final SupabaseClient _supabase = Supabase.instance.client;

  Future<Map<String, dynamic>> generatePlan({
    required String title,
    required String description,
    required String importance,
    required DateTime dueDate,
    String? revisionFeedback,
    Map<String, dynamic>? previousPlan,
  }) async {
    final body = <String, dynamic>{
      'title': title,
      'description': description,
      'importance': importance,
      'due_date': dueDate.isoDate,
      'current_date': DateTime.now().isoDate,
    };

    final cleanedRevisionFeedback = revisionFeedback?.trim();

    if (cleanedRevisionFeedback != null && cleanedRevisionFeedback.isNotEmpty) {
      body['revision_feedback'] = cleanedRevisionFeedback;
    }

    if (previousPlan != null) {
      body['previous_plan'] = previousPlan;
    }

    final response = await _supabase.functions.invoke(
      'generate-big-bro-plan',
      body: body,
    );

    final data = response.data;

    if (data is Map<String, dynamic>) {
      return data;
    }

    if (data is Map) {
      return Map<String, dynamic>.from(data);
    }

    throw Exception('Invalid Big Bro response: $data');
  }
}
