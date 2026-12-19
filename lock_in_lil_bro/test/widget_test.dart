import 'package:flutter_test/flutter_test.dart';
import 'package:lock_in_lil_bro/models/task.dart';

void main() {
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
