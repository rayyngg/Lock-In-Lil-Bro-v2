import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lock_in_lil_bro/models/task.dart';
import 'package:lock_in_lil_bro/models/task_order.dart';

void main() {
  final today = DateTime(2026, 12, 5);
  Task task(int day, int hours, TaskImportance importance) => Task(
    name: 'Task $day',
    dueDate: today.add(Duration(days: day)),
    importance: importance,
    estimatedDuration: Duration(hours: hours),
  );

  test('recommendations keep the original weights and due-date tie break', () {
    final tasks = [
      for (final day in [7, -2, 0, 3, -1])
        for (final importance in TaskImportance.values)
          for (final hours in [0, 1, 4]) task(day, hours, importance),
    ];
    final original = List.of(tasks);
    // Reference calculation kept independent from the cached implementation.
    double score(Task t) {
      int days(Task t) =>
          DateUtils.dateOnly(t.dueDate).difference(today).inDays;
      final latest = tasks.map(days).reduce(max);
      final longest = tasks
          .map((t) => t.estimatedDuration.inMinutes / 60)
          .reduce(max);
      return t.importance.score / 3 * 0.4 +
          (1 - days(t).clamp(0, latest) / latest) * 0.3 +
          (t.estimatedDuration.inMinutes / 60) / longest * 0.3;
    }

    final expected = List.of(tasks)
      ..sort((a, b) {
        final comparison = score(b).compareTo(score(a));
        return comparison == 0 ? a.dueDate.compareTo(b.dueDate) : comparison;
      });
    final order = TaskOrder(tasks);
    expect(order.recommended(today), expected);
    expect(
      order.byDueDate.first.dueDate,
      today.subtract(const Duration(days: 2)),
    );
    expect(order.byDueDate, same(order.byDueDate));
    expect(tasks, original);
  });

  test('reuse is bounded to a task snapshot and a local day', () {
    final urgent = task(0, 0, TaskImportance.low);
    final important = task(1, 0, TaskImportance.high);
    final order = TaskOrder([important, urgent]);
    final first = order.recommended(today);
    expect(first.first, same(urgent));
    expect(
      order.recommended(today.add(const Duration(hours: 23))),
      same(first),
    );
    final tomorrow = today.add(const Duration(days: 1));
    expect(order.recommended(tomorrow).first, same(important));
    expect(TaskOrder([urgent]).recommended(tomorrow), [urgent]);
    expect(TaskOrder([]).recommended(tomorrow), isEmpty);
  });
}
