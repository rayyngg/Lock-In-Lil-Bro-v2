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
  Future<void>? _initializing;
  Future<void>? _work;
  bool _needsRefill = false;
  final _iosRequests = <int, (Task, TaskReminder)>{};

  Future<void> initialize({bool prompt = true, Future<void>? startAfter}) {
    if (_isInitialized) return Future.value();
    return _initializing ??= _initialize(
      prompt,
      startAfter,
    ).whenComplete(() => _initializing = null);
  }

  Future<void> _initialize(bool prompt, Future<void>? startAfter) async {
    if (startAfter != null) await startAfter;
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

    _isInitialized = true;
    if (prompt) await requestPermissions();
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

  // Keep edits, account changes and resume events in order even when the
  // plugin is still processing earlier requests. A failure must allow retry.
  Future<void> _enqueue(Future<void> Function() action) async {
    // A fast schedule read can finish before the first frame or while the
    // OS permission sheet is open. Keep the work in order behind startup.
    if (_initializing != null) {
      try {
        await _initializing;
      } catch (_) {
        // Initialization errors are reported by the caller.
      }
    }
    if (!_isInitialized) return; // Offline demo
    final result = (_work ?? Future<void>.value())
        .then((_) => action())
        .catchError((Object error) {
          debugPrint('Could not sync task alerts: $error');
          _needsRefill = true;
        });
    _work = result;
    await result;
    if (identical(_work, result)) _work = null;
  }

  Future<void> clearAccount() => _enqueue(() async {
    _needsRefill = false;
    _iosRequests.clear();
    await _notifications.cancelAll();
  });

  Future<void> refillIfNeeded(List<Task> tasks) async {
    if (_needsRefill) await scheduleRemindersForTasks(tasks);
  }

  Future<void> scheduleRemindersForTasks(
    List<Task> tasks, {
    List<Task>? changed,
    Task? removed,
  }) {
    final ios = defaultTargetPlatform == TargetPlatform.iOS;
    final snapshot = List<Task>.of(
      ios
          ? tasks
          : removed != null
          ? const []
          : changed ?? tasks,
    );
    return _enqueue(() async {
      if (ios) {
        await _syncIOS(snapshot);
        return;
      }
      if (removed != null) {
        await _cancelRemindersForTask(removed);
        return;
      }
      for (final task in snapshot) {
        await _cancelRemindersForTask(task);
        for (final reminder in _reminders(task, DateTime.now())) {
          await _schedule(task, reminder);
        }
      }
      if (changed == null) _needsRefill = false;
    });
  }

  Iterable<TaskReminder> _reminders(Task task, DateTime now) {
    if (task.id == null || task.isCompleted) return const [];
    return upcomingReminders(
      taskId: task.id!,
      now: now,
      dueDate: task.dueDate.toLocal(),
    );
  }

  Future<void> _syncIOS(List<Task> tasks) async {
    // iOS keeps the last 64 requests added. Select by alert time across
    // the whole schedule so a later task cannot evict an imminent alert.
    const limit = 64;
    final now = DateTime.now();
    final upcoming =
        [
          for (final task in tasks)
            for (final reminder in _reminders(task, now)) (task, reminder),
        ]..sort((a, b) {
          final byTime = a.$2.time.compareTo(b.$2.time);
          return byTime != 0 ? byTime : a.$2.id.compareTo(b.$2.id);
        });
    _needsRefill = upcoming.length > limit;
    final selected = upcoming.take(limit);
    final ids = {for (final (_, alert) in selected) alert.id};
    final pending = await _notifications.pendingNotificationRequests();
    final pendingIds = pending.map((request) => request.id).toSet();
    _iosRequests.removeWhere(
      (id, _) => !ids.contains(id) || !pendingIds.contains(id),
    );
    for (final id in pendingIds) {
      if (!ids.contains(id)) {
        await _notifications.cancel(id: id);
      }
    }
    // Reuse only requests we successfully scheduled that iOS still holds.
    // Edits replace the task instance, even when its reminder IDs are stable.
    for (final (task, reminder) in selected) {
      if (_iosRequests[reminder.id] == (task, reminder)) continue;
      await _schedule(task, reminder);
      _iosRequests[reminder.id] = (task, reminder);
    }
  }

  Future<void> _schedule(Task task, TaskReminder reminder) async {
    if (!reminder.time.isAfter(DateTime.now())) return;
    await _notifications.zonedSchedule(
      id: reminder.id,
      title: 'Task due in ${reminder.label}',
      body: '${task.name} is due ${task.dueDateLabel} at ${task.dueTimeLabel}.',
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

  Future<void> _cancelRemindersForTask(Task task) async {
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
