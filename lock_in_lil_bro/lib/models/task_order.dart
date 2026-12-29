import 'dart:math' show max;

import 'package:lock_in_lil_bro/models/task.dart';

/// The schedule replaces its list on writes. Each snapshot keeps at most one
/// copy per sort mode, and only if that mode has actually been requested.
class TaskOrder {
  TaskOrder(this.tasks);

  final List<Task> tasks;
  late final List<Task> byDueDate = List.of(tasks)
    ..sort((a, b) => a.dueDate.compareTo(b.dueDate));
  DateTime? _rankedDay;
  late List<Task> _ranked;

  List<Task> recommended(DateTime now) {
    if (tasks.length < 2) return tasks;
    final today = DateTime(now.year, now.month, now.day);
    if (_rankedDay == today) return _ranked;

    // Calculate the normalization factors once, outside the sort comparator.
    var maxDays = 0;
    var maxHours = 0.0;
    final inputs = tasks.map((task) {
      final due = task.dueDate;
      final days = DateTime(
        due.year,
        due.month,
        due.day,
      ).difference(today).inDays;
      final hours = task.estimatedDuration.inMinutes / 60;
      maxDays = max(maxDays, days);
      maxHours = max(maxHours, hours);
      return (task: task, days: days, hours: hours);
    }).toList();

    final ranked = inputs.map((item) {
      final importance = item.task.importance.score / 3;
      final urgency = maxDays == 0
          ? 1.0
          : 1 - item.days.clamp(0, maxDays) / maxDays;
      final effort = maxHours == 0 ? 0.0 : item.hours / maxHours;
      final score = importance * 0.4 + urgency * 0.3 + effort * 0.3;
      return (task: item.task, score: score);
    }).toList();
    ranked.sort((a, b) {
      final comparison = b.score.compareTo(a.score);
      if (comparison != 0) return comparison;
      return a.task.dueDate.compareTo(b.task.dueDate);
    });
    _rankedDay = today;
    return _ranked = ranked.map((item) => item.task).toList(growable: false);
  }
}
