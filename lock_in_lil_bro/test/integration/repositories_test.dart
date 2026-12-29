import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:lock_in_lil_bro/models/event.dart';
import 'package:lock_in_lil_bro/services/auth_service.dart';
import 'package:lock_in_lil_bro/services/big_bro_ai_service.dart';
import 'package:lock_in_lil_bro/services/big_bro_task_service.dart';
import 'package:lock_in_lil_bro/services/bro_insight_service.dart';
import 'package:lock_in_lil_bro/services/calendar_cosmetic_service.dart';
import 'package:lock_in_lil_bro/services/event_repository.dart';
import 'package:lock_in_lil_bro/services/focus_session_repository.dart';
import 'package:lock_in_lil_bro/services/task_repository.dart';
import '../support/test_backend.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final server = TestBackend();
  setUpAll(() async {
    await server.initialize();
    await server.signIn();
  });
  tearDownAll(() => Supabase.instance.dispose());
  setUp(() {
    server.requests.clear();
    server.owned.retainAll({'green'});
    server.equipped = 'green';
    server.tasks.clear();
    server.events.clear();
    server.sessions.clear();
    server.reject = null;
  });
  tearDown(() => expect(server.unexpected, isEmpty));

  test('concurrent account syncs share work and allow a fresh retry', () async {
    server.reject = 'GET /rest/v1/profiles';
    await expectLater(
      Future.wait([
        AuthService.ensureProfileAndDevice(),
        AuthService.ensureProfileAndDevice(),
      ]),
      throwsA(isA<PostgrestException>()),
    );
    expect(server.requests, hasLength(1));
    server.reject = null;
    await AuthService.ensureProfileAndDevice();
    expect(server.requests.where((r) => r.method == 'GET'), hasLength(2));
  });

  test(
    'editing an event keeps the same local wall time as creating it',
    () async {
      final events = EventRepository();
      final local = DateTime(2026, 12, 21, 1, 15);
      final event = await events.addEvent(
        Event(name: 'Lesson', eventDate: local, profileId: TestBackend.userId),
      );
      expect(event.eventDate, local);
      final edited = await events.updateEventDetails(
        eventId: event.id!,
        name: 'Lecture',
        eventDate: local,
      );
      expect(server.events.single['event_date'], '2026-12-21 01:15:00');
      expect(edited.eventDate, local);
      expect((await events.fetchEvents()).single.name, 'Lecture');
      await events.deleteEvent(event.id!);
      expect(server.events, isEmpty);
    },
  );

  test(
    'task queries are scoped and edits persist minutes and UTC deadlines',
    () async {
      final tasks = TaskRepository();
      server.tasks.add({
        'id': 't1',
        'user_id': TestBackend.userId,
        'is_completed': false,
        'due_date': '2026-05-01T00:00:00Z',
        'name': 'Math',
      });
      final task = (await tasks.fetchTasks()).single;
      expect(
        server.requests.single.url.queryParameters,
        containsPair('user_id', 'eq.${TestBackend.userId}'),
      );
      expect(
        server.requests.single.url.queryParameters,
        containsPair('is_completed', 'eq.false'),
      );
      final date = DateTime(2027, 2, 3, 4, 15);
      await tasks.updateTaskDetails(
        taskId: task.id,
        name: 'Biology',
        dueDate: date,
        importance: task.importance,
        estimatedMinutes: 45,
      );
      final row = server.tasks.single;
      expect(row['due_date'], date.toUtc().toIso8601String());
      expect(row['estimated_minutes'], 45);
      await tasks.deleteTask(task.id!);
      expect(server.tasks, isEmpty);
    },
  );

  test(
    'focus lifecycle sends elapsed seconds and reads the completed session',
    () async {
      final repo = FocusSessionRepository();
      final started = await repo.startSession();
      expect(started.endedAt, isNull);
      expect(
        jsonDecode(server.requests.single.body).keys,
        unorderedEquals(['user_id', 'started_at']),
      );
      final result = await repo.endSessionAndAward(
        sessionId: started.id,
        disruptionCount: 3,
        duration: const Duration(seconds: 1799, milliseconds: 950),
      );
      expect(result.session.durationSeconds, 1799);
      expect(result.session.disruptionCount, 3);
      expect(result.session.endedAt, isNotNull);
      expect((await repo.fetchSessions()).single.durationLabel, '29m 59s');
    },
  );

  test(
    'revision context is sent and accepted subtasks are saved in one batch',
    () async {
      final due = DateTime.now().add(const Duration(days: 3));
      final plan = await BigBroAiService().generatePlan(
        title: 'Physics',
        description: 'Study',
        importance: 'High',
        dueDate: due,
        revisionFeedback: '  Shorter  ',
        previousPlan: {'plan_title': 'Old'},
      );
      final input = jsonDecode(server.requests.single.body);
      expect(input['revision_feedback'], 'Shorter');
      expect(input['previous_plan'], {'plan_title': 'Old'});
      final steps = plan['subtasks'] as List;
      steps.first['estimated_minutes'] = 1;
      steps.last['estimated_minutes'] = 999;
      final saved = await BigBroTaskService().insertGeneratedSubtasks(
        subtasks: steps,
        finalDueDate: due,
      );
      expect(
        saved.map((task) => task.id),
        server.tasks.map((row) => row['id']),
      );
      expect(server.requests.length, 2);
      final rows = jsonDecode(server.requests.last.body) as List;
      expect(rows.map((row) => row['estimated_minutes']), [5, 25, 240]);
      expect(rows, everyElement(isNot(contains('bro_coins_awarded'))));
      expect(rows, everyElement(isNot(contains('is_completed'))));
      expect(rows.first['name'], 'Read\n\nChapter one');
      expect(rows.first['importance'], 'high');
      expect(
        DateTime.parse(rows.first['due_date']).toLocal(),
        DateTime(due.year, due.month, due.day, 14, 30),
      );
    },
  );

  test('a malformed plan never inserts a partial batch', () async {
    await expectLater(
      BigBroTaskService().insertGeneratedSubtasks(
        subtasks: [
          {'title': 'valid', 'due_date': '2035-01-01'},
          null,
        ],
        finalDueDate: DateTime.now().add(const Duration(days: 2)),
      ),
      throwsException,
    );
    expect(server.requests, isEmpty);
  });

  test('manual insight refresh bypasses the cached request', () async {
    final service = BroInsightService();
    expect((await service.fetchBroInsight())['cached'], isTrue);
    expect(
      (await service.fetchBroInsight(forceRefresh: true))['cached'],
      isFalse,
    );
    expect(server.requests.map((r) => jsonDecode(r.body)['force_refresh']), [
      false,
      true,
    ]);
  });

  test('insufficient credit never debits or equips the item', () async {
    server.profile['credits'] = 499;
    await expectLater(
      CalendarCosmeticService.inventory(
        action: CosmeticAction.purchase,
        id: 'blue',
      ),
      throwsA(predicate((e) => e.toString().contains('1 more'))),
    );
    expect(server.profile['credits'], 499);
    expect(server.owned, {'green'});
    expect(server.equipped, 'green');
  });

  test(
    'an empty device restores the account theme without sending a price or balance',
    () async {
      server.profile['credits'] = 600;
      final purchase = await CalendarCosmeticService.inventory(
        action: CosmeticAction.purchase,
        id: 'red',
      );
      expect(purchase.credits, 100);
      expect(jsonDecode(server.requests.single.body), {
        'p_account_id': TestBackend.userId,
        'p_action': 'purchase',
        'p_id': 'red',
      });
      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();
      await CalendarCosmeticService.loadCachedTheme();
      expect(CalendarCosmeticService.equippedId.value, 'green');
      final restored = await CalendarCosmeticService.inventory();
      expect(restored.owned, {'green', 'red'});
      expect(restored.credits, 100);
      expect(CalendarCosmeticService.equippedId.value, 'red');
    },
  );

  test('legacy sync only presents colors for the current account', () async {
    final prefs = await SharedPreferences.getInstance();
    const prefix = 'calendar_cosmetics_${TestBackend.userId}';
    await prefs.setStringList('calendar_cosmetics_guest_owned', ['yellow']);
    await prefs.setStringList('${prefix}_owned', ['blue']);
    await prefs.setString('${prefix}_equipped', 'blue');
    final result = await CalendarCosmeticService.inventory();
    expect(jsonDecode(server.requests.single.body), {
      'p_account_id': TestBackend.userId,
      'p_action': 'sync',
      'p_id': 'blue',
      'p_legacy_ids': ['blue'],
    });
    expect(result.owned, {'green'});
    expect(CalendarCosmeticService.equippedId.value, 'green');
  });
}
