import 'package:flutter_test/flutter_test.dart';

import 'package:lock_in_lil_bro/services/reminder_schedule.dart';

void main() {
  final due = DateTime.utc(2026, 7, 28, 12);
  final ids = [124046870, 140824489, 90491632, 107269251, 191157346];
  reminders(DateTime now) =>
      upcomingReminders(taskId: 'task', dueDate: due, now: now);

  test('all five reminders use the original offsets and cancellation IDs', () {
    final all = reminders(DateTime.utc(2026, 7, 21)).toList();
    expect(all.map((r) => r.id), ids);
    expect(reminderIds('task'), ids);
    expect(all.map((r) => r.label), [
      '5 days',
      '3 days',
      '1 day',
      '12 hours',
      '1 hour',
    ]);
    expect(all.map((r) => r.time), [
      DateTime.utc(2026, 7, 23, 12),
      DateTime.utc(2026, 7, 25, 12),
      DateTime.utc(2026, 7, 27, 12),
      DateTime.utc(2026, 7, 28),
      DateTime.utc(2026, 7, 28, 11),
    ]);
  });

  test('skips reminders at or before now without renumbering', () {
    final remaining = reminders(DateTime.utc(2026, 7, 27, 12));
    expect(remaining.map((r) => r.id), ids.skip(3));
  });

  test('overdue tasks have no reminders', () {
    expect(reminders(DateTime.utc(2026, 7, 28, 13)), isEmpty);
  });

  test('only the one-hour reminder remains six hours before the deadline', () {
    final last = reminders(DateTime.utc(2026, 7, 28, 6)).single;
    expect(last.id, ids.last);
    expect(last.time, DateTime.utc(2026, 7, 28, 11));
  });
}
