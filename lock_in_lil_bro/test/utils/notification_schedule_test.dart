import 'package:flutter_test/flutter_test.dart';

List<Duration> reminderOffsetsBeforeDueDate() {
  return const [
    Duration(days: 5),
    Duration(days: 3),
    Duration(days: 1),
    Duration(hours: 12),
    Duration(hours: 3),
    Duration(hours: 1),
  ];
}

List<DateTime> calculateReminderTimes({
  required DateTime dueDate,
  required DateTime now,
}) {
  return reminderOffsetsBeforeDueDate()
      .map((offset) => dueDate.subtract(offset))
      .where((reminderTime) => reminderTime.isAfter(now))
      .toList();
}

void main() {
  group('Notification scheduling', () {
    test('schedules all six reminders for a task due more than 5 days away', () {
      final now = DateTime.utc(2026, 7, 21, 12);
      final dueDate = DateTime.utc(2026, 7, 28, 12);

      final reminders = calculateReminderTimes(
        dueDate: dueDate,
        now: now,
      );

      expect(reminders.length, 6);
      expect(reminders[0], DateTime.utc(2026, 7, 23, 12));
      expect(reminders[1], DateTime.utc(2026, 7, 25, 12));
      expect(reminders[2], DateTime.utc(2026, 7, 27, 12));
      expect(reminders[3], DateTime.utc(2026, 7, 28, 0));
      expect(reminders[4], DateTime.utc(2026, 7, 28, 9));
      expect(reminders[5], DateTime.utc(2026, 7, 28, 11));
    });

    test('skips reminder times that are already in the past', () {
      final now = DateTime.utc(2026, 7, 27, 12);
      final dueDate = DateTime.utc(2026, 7, 28, 12);

      final reminders = calculateReminderTimes(
        dueDate: dueDate,
        now: now,
      );

      expect(reminders.length, 3);
      expect(reminders, contains(DateTime.utc(2026, 7, 28, 0)));
      expect(reminders, contains(DateTime.utc(2026, 7, 28, 9)));
      expect(reminders, contains(DateTime.utc(2026, 7, 28, 11)));
    });

    test('does not schedule notifications for overdue tasks', () {
      final now = DateTime.utc(2026, 7, 28, 13);
      final dueDate = DateTime.utc(2026, 7, 28, 12);

      final reminders = calculateReminderTimes(
        dueDate: dueDate,
        now: now,
      );

      expect(reminders, isEmpty);
    });

    test('does not schedule past 5-day or 3-day reminders for near deadline task', () {
      final now = DateTime.utc(2026, 7, 27, 10);
      final dueDate = DateTime.utc(2026, 7, 27, 16);

      final reminders = calculateReminderTimes(
        dueDate: dueDate,
        now: now,
      );

      expect(reminders.length, 2);
      expect(reminders, contains(DateTime.utc(2026, 7, 27, 13)));
      expect(reminders, contains(DateTime.utc(2026, 7, 27, 15)));
    });
  });
}
