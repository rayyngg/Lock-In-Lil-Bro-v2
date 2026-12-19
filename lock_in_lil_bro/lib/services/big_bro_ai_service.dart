import 'package:supabase_flutter/supabase_flutter.dart';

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
      'due_date': _formatDate(dueDate),
      'current_date': _formatDate(DateTime.now()),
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

  String _formatDate(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');

    return '$year-$month-$day';
  }
}
