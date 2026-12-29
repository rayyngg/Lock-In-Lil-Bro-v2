import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:lock_in_lil_bro/models/task.dart';
import 'package:lock_in_lil_bro/services/reminder_schedule.dart';
import 'package:lock_in_lil_bro/services/task_reminder_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final service = TaskReminderService.instance;
  final calls = <MethodCall>[];
  final pending = <int, Map<dynamic, dynamic>>{};
  var rejectSchedule = false;

  setUp(() async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    IOSFlutterLocalNotificationsPlugin.registerWith();
    calls.clear();
    pending.clear();
    rejectSchedule = false;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      const MethodChannel('flutter_timezone'),
      (_) async => 'Asia/Singapore',
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('dexterous.com/flutter/local_notifications'),
      (call) async {
        calls.add(call);
        switch (call.method) {
          case 'requestPermissions':
            return false;
          case 'pendingNotificationRequests':
            return pending.values.toList();
          case 'zonedSchedule':
            if (rejectSchedule) throw PlatformException(code: 'unavailable');
            final request = call.arguments as Map;
            pending[request['id'] as int] = request;
          case 'cancel':
            pending.remove(call.arguments as int);
          case 'cancelAll':
            pending.clear();
        }
        return true;
      },
    );
    await service.initialize();
  });
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  Task task(int index) => Task(
    id: 'task-$index',
    name: 'Study $index',
    dueDate: DateTime.now().add(Duration(days: 6 + index)),
    importance: TaskImportance.medium,
    estimatedDuration: const Duration(hours: 1),
  );

  test(
    'iOS requests alerts without Android permissions and tolerates denial',
    () async {
      calls.clear();
      await service.requestPermissions();
      expect(calls.single.method, 'requestPermissions');
      expect(calls.single.arguments, containsPair('alert', true));
      expect(calls.single.arguments, containsPair('sound', true));
      expect(calls.single.arguments, containsPair('badge', true));
    },
  );

  test(
    'iOS prioritizes the nearest 64 across tasks and refills freed slots',
    () async {
      final tasks = List.generate(13, task).reversed.toList();
      await service.scheduleRemindersForTasks(tasks);
      expect(pending, hasLength(64));
      final last = reminderIds('task-12').last;
      expect(pending, isNot(contains(last)));
      expect(pending.keys, containsAll(reminderIds('task-0')));
      calls.clear();
      await service.refillIfNeeded(tasks);
      expect(calls.map((call) => call.method), ['pendingNotificationRequests']);
      pending.remove(reminderIds('task-0').first);
      await service.refillIfNeeded(tasks);
      expect(
        calls.where((call) => call.method == 'zonedSchedule'),
        hasLength(1),
      );
      expect(pending, hasLength(64));
      final removed = tasks.removeLast();
      calls.clear();
      await service.scheduleRemindersForTasks(tasks, removed: removed);
      expect(
        calls.where((call) => call.method == 'zonedSchedule'),
        hasLength(1),
      );
      expect(pending, hasLength(60));
      expect(pending, contains(last));
      expect(
        pending.values.any((request) => request['payload'] == removed.id),
        isFalse,
      );
    },
  );

  test(
    'editing replaces matching IDs, failed scheduling retries and logout clears pending work',
    () async {
      final item = task(0);
      rejectSchedule = true;
      await service.scheduleRemindersForTasks([item]);
      expect(pending, isEmpty);
      rejectSchedule = false;
      await service.refillIfNeeded([item]);
      expect(pending, hasLength(5));
      final edited = item.copyWith(
        name: 'Updated',
        dueDate: DateTime.now().add(const Duration(hours: 2)),
      );
      await service.scheduleRemindersForTasks([edited]);
      final request = pending.values.single;
      expect(request['id'], reminderIds('task-0').last);
      expect(request['body'], startsWith('Updated'));
      expect(request['title'], 'Task due in 1 hour');
      expect(
        request['platformSpecifics']['threadIdentifier'],
        'task_due_date_reminders',
      );
      await Future.wait([
        service.scheduleRemindersForTasks([item]),
        service.clearAccount(),
      ]);
      expect(pending, isEmpty);
    },
  );
}
