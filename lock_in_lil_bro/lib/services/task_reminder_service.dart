import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';

import 'package:lock_in_lil_bro/models/task.dart';
import 'package:lock_in_lil_bro/services/reminder_schedule.dart';

import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

class TaskReminderService {
  TaskReminderService._();

  static final TaskReminderService instance = TaskReminderService._();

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

    final reminders = upcomingReminders(
      taskId: task.id!,
      now: DateTime.now(),
      dueDate: task.dueDate.toLocal(),
    );
    for (final reminder in reminders) {
      await _notifications.zonedSchedule(
        id: reminder.id,
        title: 'Task due in ${reminder.label}',
        body:
            '${task.name} is due ${task.dueDateLabel} at ${task.dueTimeLabel}.',
        scheduledDate: tz.TZDateTime.from(reminder.time, tz.local),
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

    for (final id in reminderIds(task.id!)) {
      await _notifications.cancel(id: id);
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
}
