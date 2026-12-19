import 'package:supabase_flutter/supabase_flutter.dart';

class BigBroTaskService {
  final SupabaseClient _supabase = Supabase.instance.client;

  Future<void> insertGeneratedSubtasks({
    required List<dynamic> subtasks,
    required String parentBigTaskTitle,
    required DateTime finalDueDate,
  }) async {
    final user = _supabase.auth.currentUser;

    if (user == null) {
      throw Exception('User not logged in');
    }

    if (subtasks.isEmpty) {
      throw Exception('No Big Bro subtasks to save.');
    }

    final rows = subtasks.map<Map<String, dynamic>>((subtask) {
      if (subtask is! Map) {
        throw Exception('Generated subtask has an invalid format.');
      }

      final item = Map<String, dynamic>.from(subtask);

      final name = _buildTaskName(item);
      final dueDate = _buildDueDateTime(item);
      final validatedDueDate = _clampDueDateWithinAllowedRange(
        dueDate: dueDate,
        finalDueDate: finalDueDate,
      );

      final normalizedImportance = _normalizeImportance(item['importance']);
      final estimatedMinutes = _parseEstimatedMinutes(
        item['estimated_minutes'],
      );

      return {
        'user_id': user.id,
        'name': name,
        'due_date': validatedDueDate.toUtc().toIso8601String(),
        'importance': normalizedImportance,
        'estimated_minutes': estimatedMinutes,
        'is_completed': false,
        'bro_coins_awarded': 0,
      };
    }).toList();

    await _supabase.from('tasks').insert(rows);
  }

  String _buildTaskName(Map<String, dynamic> item) {
    final title = item['title']?.toString().trim() ?? '';
    final description = item['description']?.toString().trim() ?? '';

    if (title.isNotEmpty && description.isNotEmpty) {
      return '$title\n\n$description';
    }

    if (title.isNotEmpty) {
      return title;
    }

    if (description.isNotEmpty) {
      return description;
    }

    return 'Big Bro task';
  }

  DateTime _buildDueDateTime(Map<String, dynamic> item) {
    final dueDateValue = item['due_date'];

    if (dueDateValue == null || dueDateValue.toString().trim().isEmpty) {
      throw Exception('Generated subtask is missing a due date.');
    }

    final parsedDate = DateTime.parse(dueDateValue.toString());

    final suggestedTime = item['suggested_time']?.toString();
    final timeParts = _parseSuggestedTime(suggestedTime);

    return DateTime(
      parsedDate.year,
      parsedDate.month,
      parsedDate.day,
      timeParts.$1,
      timeParts.$2,
    );
  }

  DateTime _clampDueDateWithinAllowedRange({
    required DateTime dueDate,
    required DateTime finalDueDate,
  }) {
    final now = DateTime.now();

    final startOfToday = DateTime(now.year, now.month, now.day);

    final finalDeadlineEndOfDay = DateTime(
      finalDueDate.year,
      finalDueDate.month,
      finalDueDate.day,
      23,
      59,
      0,
    );

    if (finalDeadlineEndOfDay.isBefore(now)) {
      throw Exception('Final Big Bro due date has already passed.');
    }

    var adjustedDueDate = dueDate;

    if (adjustedDueDate.isBefore(startOfToday)) {
      adjustedDueDate = DateTime(
        now.year,
        now.month,
        now.day,
        adjustedDueDate.hour,
        adjustedDueDate.minute,
      );
    }

    if (adjustedDueDate.isBefore(now)) {
      adjustedDueDate = _roundUpToNext15Minutes(
        now.add(const Duration(minutes: 15)),
      );
    }

    if (adjustedDueDate.isAfter(finalDeadlineEndOfDay)) {
      return finalDeadlineEndOfDay;
    }

    return adjustedDueDate;
  }

  DateTime _roundUpToNext15Minutes(DateTime dateTime) {
    final minutesToAdd = 15 - (dateTime.minute % 15);
    final rounded = dateTime.add(Duration(minutes: minutesToAdd));

    return DateTime(
      rounded.year,
      rounded.month,
      rounded.day,
      rounded.hour,
      rounded.minute,
    );
  }

  (int, int) _parseSuggestedTime(String? suggestedTime) {
    if (suggestedTime == null || suggestedTime.trim().isEmpty) {
      return (23, 59);
    }

    final match = RegExp(
      r'^(\d{1,2}):(\d{2})',
    ).firstMatch(suggestedTime.trim());

    if (match == null) {
      return (23, 59);
    }

    final hour = int.tryParse(match.group(1) ?? '') ?? 23;
    final minute = int.tryParse(match.group(2) ?? '') ?? 59;

    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) {
      return (23, 59);
    }

    return (hour, minute);
  }

  String _normalizeImportance(dynamic value) {
    final normalized = value?.toString().trim().toLowerCase();

    switch (normalized) {
      case 'low':
        return 'low';
      case 'high':
        return 'high';
      case 'medium':
        return 'medium';
      default:
        return 'medium';
    }
  }

  int _parseEstimatedMinutes(dynamic value) {
    if (value == null) {
      return 30;
    }

    int? parsed;

    if (value is int) {
      parsed = value;
    } else if (value is num) {
      parsed = value.round();
    } else {
      parsed = int.tryParse(value.toString());
    }

    if (parsed == null || parsed <= 0) {
      return 30;
    }

    if (parsed < 5) {
      return 5;
    }

    if (parsed > 240) {
      return 240;
    }

    return parsed;
  }
}
