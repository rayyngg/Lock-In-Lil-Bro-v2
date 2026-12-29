import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:lock_in_lil_bro/main.dart';
import 'package:lock_in_lil_bro/services/task_reminder_service.dart';
import '../support/test_backend.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final server = TestBackend();
  final notifications = <MethodCall>[];
  final focusCalls = <String>[];
  final focusStates = <bool>[];
  bool hasDnd = false;
  setUpAll(() async {
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    await server.initialize();
    await server.signIn();
  });
  setUp(() async {
    server.requests.clear();
    server.responseDelays.clear();
    notifications.clear();
    focusCalls.clear();
    focusStates.clear();
    hasDnd = false;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      const MethodChannel('flutter_timezone'),
      (_) async => 'Asia/Singapore',
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('dexterous.com/flutter/local_notifications'),
      (call) async {
        notifications.add(call);
        if (call.method == 'pendingNotificationRequests') return [];
        return true;
      },
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('lock_in_lil_bro/focus_mode'),
      (call) async {
        focusCalls.add(call.method);
        if (call.method == 'setFocusActive') {
          focusStates.add(call.arguments as bool);
        }
        if (call.method == 'isGuidedAccessActive') return true;
        if (call.method == 'hasDndPermission') return hasDnd;
        if (call.method == 'enableDnd') return 1;
        return null;
      },
    );
    await TaskReminderService.instance.initialize();
  });
  tearDownAll(() => Supabase.instance.dispose());
  tearDown(() {
    expect(server.unexpected, isEmpty);
    server.reject = null;
    server.profile['credits'] = 600;
    server.profile['username'] = 'Tester';
    server.tasks.clear();
    server.taskPayments.clear();
    server.events.clear();
    server.sessions.clear();
    server.owned.retainAll({'green'});
    server.equipped = 'green';
    server.restores = 0;
  });

  // The Functions SDK's JSON worker runs on a real isolate. Give it event
  // loop turns while advancing the widget binding's simulated frames.
  Future<void> settle(WidgetTester tester) async {
    for (var frame = 0; frame < 120; frame++) {
      await tester.pump(const Duration(milliseconds: 50));
      if (!tester.binding.hasScheduledFrame) return;
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    }
    fail('Screen did not settle after 120 frames');
  }

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(390, 844),
  }) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MyApp());
    await settle(tester);
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await settle(tester);
    await tester.tap(finder);
    await settle(tester);
  }

  int count(String route) =>
      server.requests.where((r) => '${r.method} ${r.url.path}' == route).length;

  const insights = 'POST /functions/v1/generate-bro-insight';
  const history = 'GET /rest/v1/focus_sessions';

  testWidgets('a failed event read can retry without reloading tasks', (
    tester,
  ) async {
    server.reject = 'GET /rest/v1/events';
    await open(tester);
    expect(find.text('Your tasks'), findsOneWidget);
    await tap(tester, find.text('Events'));
    server.reject = null;
    await tap(tester, find.text('Retry loading events'));
    expect(find.text('Your events'), findsOneWidget);
    expect(count('GET /rest/v1/tasks'), 1);
    expect(count('GET /rest/v1/events'), 2);
  });

  testWidgets('tabs load once on demand and keep drafts and reports', (
    tester,
  ) async {
    await open(tester);
    expect(count(history), 0);
    expect(count(insights), 0);
    await tap(tester, find.text('Big Bro'));
    await tester.enterText(find.byType(TextFormField).first, 'Draft');
    await tap(tester, find.text('Focus'));
    await tap(tester, find.text('Insights'));
    expect(find.text('Cached result'), findsOneWidget);
    await tap(tester, find.text('Big Bro'));
    expect(find.text('Draft'), findsOneWidget);
    await tap(tester, find.text('Insights'));
    await tap(tester, find.text('Focus'));
    expect(count(history), 1);
    expect(count(insights), 1);

    hasDnd = true;
    await tap(tester, find.text('Lock In'));
    await tap(tester, find.text('Profile'));
    await tap(tester, find.text('Focus'));
    await tap(tester, find.text('Locked In'));
    expect(count(insights), 1);
    final report = Completer<void>();
    server.responseDelays[insights] = report.future;
    await tester.tap(find.text('Insights'));
    await tester.pump();
    expect(find.text('Cached result'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    report.complete();
    await settle(tester);
    expect(count(insights), 2);
    expect(count(history), 1);
  });

  testWidgets('a delayed history read cannot block or undo a Focus save', (
    tester,
  ) async {
    final pending = Completer<void>();
    server.responseDelays[history] = pending.future;
    hasDnd = true;
    await open(tester);
    await tester.tap(find.text('Focus'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(count(history), 1);
    await tester.tap(find.text('Lock In'));
    await tester.pump();
    await tester.pump();
    await tester.tap(find.text('Locked In'));
    await tester.pump();
    await tester.pump();
    expect(server.sessions.single['ended_at'], isNotNull);
    pending.complete();
    await settle(tester);
    expect(find.textContaining('Disruptions: 0'), findsOneWidget);
  });

  testWidgets('schedule reads overlap and edits update both cached views', (
    tester,
  ) async {
    final pending = Completer<void>();
    server.responseDelays['GET /rest/v1/tasks'] = pending.future;
    final now = DateTime.now();
    server.tasks.add({
      'id': 'task',
      'user_id': TestBackend.userId,
      'name': 'Read',
      'is_completed': false,
      'due_date': now.toUtc().toIso8601String(),
    });
    server.events.add({
      'id': 'event',
      'user_id': TestBackend.userId,
      'profile_id': TestBackend.userId,
      'name': 'Lecture',
      'event_date': now.toIso8601String(),
    });
    await tester.binding.setSurfaceSize(const Size(850, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MyApp());
    await tester.pump();
    expect(count('GET /rest/v1/tasks'), 1);
    expect(count('GET /rest/v1/events'), 1);
    await tester.tap(find.text('Events'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Lecture'), findsOneWidget);
    pending.complete();
    await settle(tester);
    await tap(tester, find.text('Tasks'));
    await tap(tester, find.text('Calendar'));
    expect(find.text('Read'), findsOneWidget);
    expect(find.text('Lecture'), findsOneWidget);
    await tap(tester, find.text('Profile'));
    await tap(tester, find.byTooltip('Edit task'));
    await tester.enterText(find.byType(TextFormField).first, 'Read chapters');
    await tap(tester, find.text('Save'));
    expect(find.text('Read chapters'), findsOneWidget);
    await tap(tester, find.text('Events'));
    await tap(tester, find.byTooltip('Edit event'));
    await tester.enterText(find.byType(TextFormField).first, 'Seminar');
    await tap(tester, find.text('Save'));
    await tap(tester, find.text('Calendar'));
    expect(find.text('Read chapters'), findsOneWidget);
    expect(find.text('Seminar'), findsOneWidget);
    expect(find.text('Lecture'), findsNothing);
    expect(count('GET /rest/v1/tasks'), 1);
    expect(count('GET /rest/v1/events'), 1);
    expect(notifications.where((c) => c.method == 'cancel'), hasLength(10));
  });

  testWidgets(
    'event list keeps a rejected deletion and removes a successful swipe',
    (tester) async {
      server.events.add({
        'id': 'event',
        'profile_id': TestBackend.userId,
        'user_id': TestBackend.userId,
        'name': 'Lecture',
        'event_date': '2026-12-21 01:15:00',
      });
      await open(tester);
      await tap(tester, find.text('Events'));
      server.reject = 'DELETE /rest/v1/events';
      await tap(tester, find.byTooltip('Delete event'));
      expect(find.text('Lecture'), findsOneWidget);
      expect(find.textContaining('Could not delete event'), findsOneWidget);
      server.reject = null;
      await tester.drag(find.text('Lecture'), const Offset(-350, 0));
      await settle(tester);
      expect(find.text('Lecture'), findsNothing);
      expect(server.events, isEmpty);
    },
  );

  testWidgets('username edits update both settings labels', (tester) async {
    await open(tester);
    await tap(tester, find.byTooltip('Settings'));
    await tap(tester, find.byTooltip('Edit username'));
    await tester.enterText(find.byType(TextField), '  Student  ');
    await tap(tester, find.text('Save'));
    expect(find.text('Student'), findsNWidgets(2));
    expect(server.profile['username'], 'Student');
  });

  testWidgets(
    'Big Bro validates input, previews a plan and imports all steps',
    (tester) async {
      await open(tester);
      await tap(tester, find.byIcon(Icons.psychology));
      await tap(tester, find.text('Ask Big Bro'));
      expect(find.text('Enter a task name.'), findsOneWidget);
      final inputs = find.byType(TextFormField);
      await tester.enterText(inputs.first, 'Study');
      await tester.enterText(inputs.last, 'Prepare notes');
      await tap(tester, find.text('Choose date'));
      await tap(tester, find.text('OK'));
      await tap(tester, find.text('Ask Big Bro'));
      expect(find.text('Study plan'), findsOneWidget);
      expect(server.tasks, isEmpty);
      await tap(tester, find.text('Use this plan'));
      expect(server.tasks, hasLength(3));
      expect(count('GET /rest/v1/tasks'), 1);
      expect(count('GET /rest/v1/events'), 1);
      expect(notifications.where((c) => c.method == 'cancel'), hasLength(15));
      await tap(tester, find.text('Profile'));
      expect(find.text('Read\n\nChapter one'), findsOneWidget);
    },
  );

  testWidgets('insight error offers a retry and shows the fresh result', (
    tester,
  ) async {
    server.reject = 'POST /functions/v1/generate-bro-insight';
    await open(tester);
    await tap(tester, find.text('Insights'));
    expect(find.text('Try again'), findsOneWidget);
    server.reject = null;
    await tap(tester, find.text('Try again'));
    expect(find.text('Fresh result'), findsOneWidget);
    expect(find.text('Try again'), findsNothing);
  });

  testWidgets(
    'focus permission denial leaves the timer idle and creates no session',
    (tester) async {
      await open(tester);
      await tap(tester, find.text('Focus'));
      await tap(tester, find.text('Lock In'));
      expect(
        find.textContaining('Please grant Do Not Disturb'),
        findsOneWidget,
      );
      expect(find.text('00:00:00'), findsOneWidget);
      expect(server.sessions, isEmpty);
    },
  );

  testWidgets(
    'one disruption per background trip, including after a save retry',
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
    (tester) async {
      hasDnd = true;
      await open(tester);
      await tap(tester, find.text('Focus'));
      void backgroundTrip() {
        for (final state in [
          AppLifecycleState.inactive,
          AppLifecycleState.hidden,
          AppLifecycleState.paused,
          AppLifecycleState.hidden,
          AppLifecycleState.inactive,
          AppLifecycleState.resumed,
        ]) {
          tester.binding.handleAppLifecycleStateChanged(state);
        }
      }

      backgroundTrip();
      await tap(tester, find.text('Lock In'));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      backgroundTrip();
      backgroundTrip();
      server.reject =
          'POST /rest/v1/rpc/complete_focus_session_with_disruptions';
      await tap(tester, find.text('Locked In'));
      expect(find.text('Retry save'), findsOneWidget);
      backgroundTrip();
      server.reject = null;
      await tap(tester, find.text('Retry save'));
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        expect(focusCalls, ['setFocusActive', 'setFocusActive']);
        expect(focusStates, [true, false]);
      } else {
        expect(focusCalls.where((name) => name == 'disableDnd'), hasLength(1));
      }
      expect(server.sessions.single['disruption_count'], 2);
      expect(find.textContaining('Disruptions: 2'), findsOneWidget);
      await tap(tester, find.text('Insights'));
      expect(find.text('Disruptions: 2'), findsOneWidget);
      await tap(tester, find.text('Focus'));
      await tap(tester, find.text('Lock In'));
      await tap(tester, find.text('Locked In'));
      expect(server.sessions.last['disruption_count'], 0);
    },
  );

  testWidgets('restoring a previous purchase does not spend coins', (
    tester,
  ) async {
    server.restores = 1;
    await open(tester);
    await tap(tester, find.byTooltip('Settings'));
    await tap(tester, find.text('Shop'));
    await tap(tester, find.text('Restore').first);
    expect(server.owned, {'red', 'green'});
    expect(server.profile['credits'], 600);
    expect(find.text('Restore'), findsNothing);
  });

  testWidgets(
    'iOS controls read the system state without starting a session',
    variant: const TargetPlatformVariant({TargetPlatform.iOS}),
    (tester) async {
      await open(tester);
      await tap(tester, find.text('Focus'));
      await tap(tester, find.text('Do Not Disturb & Guided Access'));
      expect(find.textContaining('Guided Access is active.'), findsOneWidget);
      await tap(tester, find.text('Done'));
      expect(focusCalls, ['isGuidedAccessActive']);
      expect(server.sessions, isEmpty);
    },
  );

  testWidgets(
    'failed inventory sync offers a retry before showing purchase buttons',
    (tester) async {
      server.reject = 'POST /rest/v1/rpc/calendar_cosmetic_inventory';
      await open(tester);
      await tap(tester, find.byTooltip('Settings'));
      await tap(tester, find.text('Shop'));
      expect(find.text('500 coins'), findsNothing);
      server.reject = null;
      await tap(tester, find.text('Could not load your colors. Retry'));
      expect(find.text('500 coins'), findsWidgets);
      expect(server.profile['credits'], 600);
    },
  );

  testWidgets('settings and shop agree on the balance after a purchase', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, find.byTooltip('Settings'));
    await tap(tester, find.text('Shop'));
    await tap(tester, find.text('500 coins').first);
    expect(find.text('100'), findsOneWidget);
    await tester.pageBack();
    await settle(tester);
    expect(find.text('100'), findsOneWidget);
    expect(server.profile['credits'], 100);
  });

  for (final (name, late, payments, expected) in [
    ('On time', false, 9, '+1 Bro Coin. Total: 601'),
    ('Capped', false, 10, '10 task coins in the last 24 hours'),
    ('Late', true, 0, 'Late tasks earn no Bro Coins'),
  ]) {
    testWidgets('task feedback for $name', (tester) async {
      final now = DateTime.now().toUtc();
      server.taskPayments.addAll(List.filled(payments, now));
      server.tasks.add({
        'id': 'item',
        'user_id': TestBackend.userId,
        'name': name,
        'is_completed': false,
        'due_date': now.add(Duration(minutes: late ? -1 : 1)).toIso8601String(),
      });
      await open(tester);
      await tap(tester, find.text(name));
      await tap(tester, find.text('Complete'));
      expect(find.textContaining(expected), findsOneWidget);
      expect(server.tasks.single['is_completed'], isTrue);
    });
  }

  testWidgets(
    'rejected completion and deletion keep the task available for retry',
    (tester) async {
      server.tasks.add({
        'id': 'one',
        'user_id': TestBackend.userId,
        'name': 'Keep me',
        'is_completed': false,
        'due_date': DateTime.now().toUtc().toIso8601String(),
      });
      await open(tester);
      server.reject = 'POST /rest/v1/rpc/complete_task_and_award';
      await tap(tester, find.text('Keep me'));
      await tap(tester, find.text('Complete'));
      expect(find.text('Keep me'), findsOneWidget);
      expect(find.textContaining('Could not complete task'), findsOneWidget);
      server.reject = 'DELETE /rest/v1/tasks';
      await tap(tester, find.byTooltip('Delete task'));
      expect(find.text('Keep me'), findsOneWidget);
      server.reject = null;
      await tap(tester, find.byTooltip('Delete task'));
      expect(find.text('Keep me'), findsNothing);
      expect(server.tasks, isEmpty);
      expect(notifications.where((c) => c.method == 'cancel'), hasLength(10));
    },
  );

  for (final size in const [
    Size(320, 568),
    Size(568, 320),
    Size(360, 640),
    Size(1024, 768),
  ]) {
    testWidgets(
      'all tabs fit at $size',
      variant: const TargetPlatformVariant({
        TargetPlatform.iOS,
        TargetPlatform.android,
      }),
      (tester) async {
        await open(tester, size: size);
        for (final (icon, label) in [
          (Icons.calendar_month, 'Selected date'),
          (Icons.lock, 'Lock In'),
          (Icons.psychology, 'Choose date'),
          (Icons.insights_outlined, 'Cached'),
          (Icons.person, 'Tasks'),
        ]) {
          await tap(tester, find.byIcon(icon));
          expect(find.text(label), findsOneWidget);
        }
        await tap(tester, find.byTooltip('Settings'));
        await tester.scrollUntilVisible(
          find.text('Shop'),
          120,
          scrollable: find.byType(Scrollable).first,
        );
        await tap(tester, find.text('Shop'));
        await tester.scrollUntilVisible(
          find.text('Power Red'),
          120,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('500 coins'), findsWidgets);
      },
    );
  }
}
