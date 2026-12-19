import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:lock_in_lil_bro/models/task.dart';
import 'package:lock_in_lil_bro/models/task_completion_reward.dart';

class TaskRepository {
  final SupabaseClient _client = Supabase.instance.client;

  Future<List<Task>> fetchTasks() async {
    final user = _client.auth.currentUser;

    if (user == null) {
      return [];
    }

    final rows = await _client
        .from('tasks')
        .select(
          'id, user_id, name, due_date, importance, estimated_minutes, '
          'created_at, is_completed, completed_at, bro_coins_awarded',
        )
        .eq('user_id', user.id)
        .eq('is_completed', false)
        .order('due_date', ascending: true);

    return rows
        .map<Task>((row) => Task.fromMap(Map<String, dynamic>.from(row)))
        .toList();
  }

  Future<Task> addTask(Task task) async {
    final user = _client.auth.currentUser;

    if (user == null) {
      throw Exception('User not logged in');
    }

    final row = await _client
        .from('tasks')
        .insert(task.toInsertMap(user.id))
        .select()
        .single();

    return Task.fromMap(
      Map<String, dynamic>.from(row),
    ).copyWith(dueDate: task.dueDate);
  }

  Future<Task> updateTaskDetails({
    required String taskId,
    required String name,
    required DateTime dueDate,
    required TaskImportance importance,
    required Duration estimatedDuration,
  }) async {
    final user = _client.auth.currentUser;

    if (user == null) {
      throw Exception('You must be logged in to update tasks.');
    }

    final row = await _client
        .from('tasks')
        .update({
          'name': name,
          'due_date': dueDate.toUtc().toIso8601String(),
          'importance': importance.name,
          'estimated_minutes': estimatedDuration.inMinutes,
        })
        .eq('id', taskId)
        .eq('user_id', user.id)
        .select(
          'id, user_id, name, due_date, importance, estimated_minutes, '
          'created_at, is_completed, completed_at, bro_coins_awarded',
        )
        .single();

    return Task.fromMap(Map<String, dynamic>.from(row));
  }

  Future<void> deleteTask(String taskId) async {
    await _client.from('tasks').delete().eq('id', taskId);
  }

  Future<TaskCompletionReward> updateTaskCompletion({
    required String taskId,
    required bool isCompleted,
  }) async {
    if (isCompleted) {
      final response = await _client.rpc(
        'complete_task_and_award',
        params: {'p_task_id': taskId},
      );

      final row = _firstRpcRow(response);

      return TaskCompletionReward.fromMap(row);
    }

    final row = await _client
        .from('tasks')
        .update({'is_completed': false, 'completed_at': null})
        .eq('id', taskId)
        .select()
        .single();

    return TaskCompletionReward(
      task: Task.fromMap(Map<String, dynamic>.from(row)),
      creditsAwarded: 0,
      totalCredits: 0,
    );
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
