// Keep the original index even when earlier reminders have already passed.
// The index is part of the notification ID used for cancellation.
const _leadTimes = [
  (Duration(days: 5), '5 days'),
  (Duration(days: 3), '3 days'),
  (Duration(days: 1), '1 day'),
  (Duration(hours: 12), '12 hours'),
  (Duration(hours: 1), '1 hour'),
];

Iterable<int> reminderIds(String taskId) =>
    _leadTimes.asMap().keys.map((index) => _notificationId(taskId, index));

typedef TaskReminder = ({int id, DateTime time, String label});

Iterable<TaskReminder> upcomingReminders({
  required String taskId,
  required DateTime dueDate,
  required DateTime now,
}) sync* {
  for (final (index, (offset, label)) in _leadTimes.indexed) {
    final time = dueDate.subtract(offset);
    if (time.isAfter(now)) {
      yield (id: _notificationId(taskId, index), time: time, label: label);
    }
  }
}

int _notificationId(String taskId, int reminderIndex) {
  var hash = 0x811c9dc5;

  for (final codeUnit in '$taskId:$reminderIndex'.codeUnits) {
    hash ^= codeUnit;
    hash = (hash * 0x01000193) & 0x7fffffff;
  }

  return hash;
}
