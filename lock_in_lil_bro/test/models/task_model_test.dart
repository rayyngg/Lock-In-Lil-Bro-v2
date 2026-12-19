import 'package:flutter_test/flutter_test.dart';

import 'package:lock_in_lil_bro/models/task.dart';

void main() {
  group('Task model', () {
    test('parses task from Supabase map', () {
      final task = Task.fromMap({
        'id': 'task-1',
        'profile_id': 'user-1',
        'user_id': 'user-1',
        'name': 'Finish Orbital README',
        'due_date': '2026-07-27T12:00:00Z',
        'importance': 'HIGH',
        'estimated_minutes': 90,
        'is_completed': false,
        'bro_coins_awarded': 0,
        'created_at': '2026-07-21T12:00:00Z',
      });

      expect(task.name, 'Finish Orbital README');
      expect(task.importance, TaskImportance.high);
      expect(task.estimatedDuration.inMinutes, 90);
      expect(task.isCompleted, isFalse);
      expect(task.broCoinsAwarded, 0);
    });

    test('inserting a copy of a task omits completion and reward fields', () {
      final task = Task(
        name: 'Test task',
        dueDate: DateTime.utc(2026, 7, 27, 12),
        importance: TaskImportance.medium,
        estimatedDuration: const Duration(minutes: 45),
        isCompleted: true,
        broCoinsAwarded: 25,
      );

      final map = task.toInsertMap('user-1');

      expect(map, {
        'user_id': 'user-1',
        'name': 'Test task',
        'due_date': '2026-07-27T12:00:00.000Z',
        'importance': 'medium',
        'estimated_minutes': 45,
      });
    });

    test('copyWith updates only selected fields', () {
      final original = Task(
        name: 'Original task',
        dueDate: DateTime.utc(2026, 7, 24, 10),
        importance: TaskImportance.low,
        estimatedDuration: const Duration(minutes: 30),
      );

      final updated = original.copyWith(
        name: 'Updated task',
        importance: TaskImportance.high,
      );

      expect(updated.name, 'Updated task');
      expect(updated.importance, TaskImportance.high);
      expect(updated.dueDate, original.dueDate);
      expect(updated.estimatedDuration, original.estimatedDuration);
    });
  });

  test('task formats due date and time labels', () {
    final task = Task(
      name: 'Finish project',
      dueDate: DateTime(2026, 7, 2, 14, 30),
      importance: TaskImportance.high,
      estimatedDuration: const Duration(hours: 2),
    );

    expect(task.dueDateLabel, '7/2/2026');
    expect(task.dueTimeLabel, '2:30 PM');
    expect(task.importanceLabel, 'High');
    expect(task.estimatedLabel, '2h');
  });
}
