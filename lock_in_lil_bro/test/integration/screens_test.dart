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
  setUpAll(() async {
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    await server.initialize();
    await server.signIn();
  });
  setUp(() async {
    notifications.clear();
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
        return true;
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
    server.events.clear();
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

  testWidgets('compact phones can reach each section without layout errors', (
    tester,
  ) async {
    await open(tester, size: const Size(360, 640));
    for (final (icon, label) in [
      (Icons.calendar_month, 'Selected date'),
      (Icons.lock, 'Lock In'),
      (Icons.psychology, 'Choose date'),
      (Icons.insights_outlined, 'Cached'),
      (Icons.person, 'Your tasks'),
    ]) {
      await tap(tester, find.byIcon(icon));
      expect(find.text(label), findsOneWidget);
    }
  });
}
