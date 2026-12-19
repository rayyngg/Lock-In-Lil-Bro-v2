import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:lock_in_lil_bro/models/task.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

class TaskReminderService {
  TaskReminderService._();

  static final TaskReminderService instance = TaskReminderService._();

  static const List<_ReminderLeadTime> _leadTimes = [
    _ReminderLeadTime(Duration(days: 5), '5 days'),
    _ReminderLeadTime(Duration(days: 3), '3 days'),
    _ReminderLeadTime(Duration(days: 1), '1 day'),
    _ReminderLeadTime(Duration(hours: 12), '12 hours'),
    _ReminderLeadTime(Duration(hours: 1), '1 hour'),
  ];

  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();

  bool _isInitialized = false;

  Future<void> initialize() async {
    if (_isInitialized) {
      return;
    }

    tz_data.initializeTimeZones();
    await _setLocalTimeZone();

    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    const darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    await _notifications.initialize(
      settings: const InitializationSettings(
        android: androidSettings,
        iOS: darwinSettings,
        macOS: darwinSettings,
      ),
    );

    await requestPermissions();

    _isInitialized = true;
  }

  Future<void> requestPermissions() async {
    final androidNotifications = _notifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();

    await androidNotifications?.requestNotificationsPermission();
    await androidNotifications?.requestExactAlarmsPermission();

    await _notifications
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >()
        ?.requestPermissions(alert: true, badge: true, sound: true);

    await _notifications
        .resolvePlatformSpecificImplementation<
          MacOSFlutterLocalNotificationsPlugin
        >()
        ?.requestPermissions(alert: true, badge: true, sound: true);
  }

  Future<void> scheduleRemindersForTasks(List<Task> tasks) async {
    for (final task in tasks) {
      await scheduleRemindersForTask(task);
    }
  }

  Future<void> scheduleRemindersForTask(Task task) async {
    await cancelRemindersForTask(task);

    if (task.id == null || task.isCompleted) {
      return;
    }

    final now = DateTime.now();
    final dueDate = task.dueDate.toLocal();

    for (var index = 0; index < _leadTimes.length; index += 1) {
      final leadTime = _leadTimes[index];
      final scheduledAt = dueDate.subtract(leadTime.duration);

      if (!scheduledAt.isAfter(now)) {
        continue;
      }

      await _notifications.zonedSchedule(
        id: _notificationId(task.id!, index),
        title: 'Task due in ${leadTime.label}',
        body:
            '${task.name} is due ${task.dueDateLabel} at ${task.dueTimeLabel}.',
        scheduledDate: tz.TZDateTime.from(scheduledAt, tz.local),
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'task_due_date_reminders',
            'Task due date reminders',
            channelDescription: 'Reminders before task due dates.',
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(
            threadIdentifier: 'task_due_date_reminders',
          ),
          macOS: DarwinNotificationDetails(
            threadIdentifier: 'task_due_date_reminders',
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        payload: task.id,
      );
    }
  }

  Future<void> cancelRemindersForTask(Task task) async {
    if (task.id == null) {
      return;
    }

    for (var index = 0; index < _leadTimes.length; index += 1) {
      await _notifications.cancel(id: _notificationId(task.id!, index));
    }
  }

  Future<void> _setLocalTimeZone() async {
    try {
      final timeZone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(timeZone.identifier));
    } catch (error) {
      debugPrint('Could not set local notification time zone: $error');
      tz.setLocalLocation(tz.UTC);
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
}

class _ReminderLeadTime {
  const _ReminderLeadTime(this.duration, this.label);

  final Duration duration;
  final String label;
}
