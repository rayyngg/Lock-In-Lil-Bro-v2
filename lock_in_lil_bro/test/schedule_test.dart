import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:lock_in_lil_bro/models/event.dart';
import 'package:lock_in_lil_bro/models/task.dart';
import 'package:lock_in_lil_bro/views/add_event_view.dart';
import 'package:lock_in_lil_bro/views/add_task_view.dart';
import 'package:lock_in_lil_bro/views/calendar_view.dart';
import 'package:lock_in_lil_bro/views/edit_event_dialog.dart';
import 'package:lock_in_lil_bro/views/edit_task_dialog.dart';
import 'package:lock_in_lil_bro/views/profile_view.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'https://example.invalid',
      publishableKey: 'test-key',
    );
  });
  tearDownAll(() => Supabase.instance.dispose());

  test('task and event labels use the same date and 12-hour clock', () {
    for (final (hour, expected) in [
      (0, '12:05 AM'),
      (12, '12:05 PM'),
      (23, '11:05 PM'),
    ]) {
      final date = DateTime(2026, 2, 3, hour, 5);
      final event = Event(name: 'Event', eventDate: date, profileId: 'user');
      final task = Task(
        name: 'Task',
        dueDate: date,
        importance: TaskImportance.low,
        estimatedDuration: Duration.zero,
      );
      expect([event.dateLabel, task.dueDateLabel], everyElement('2/3/2026'));
      expect([event.timeLabel, task.dueTimeLabel], everyElement(expected));
    }
  });

  for (final calendar in [false, true]) {
    testWidgets(
      'task confirmation in ${calendar ? "calendar" : "profile"} respects cancel and complete',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(850, 1100));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final task = Task(
          name: 'Read',
          dueDate: DateTime.now(),
          importance: TaskImportance.medium,
          estimatedDuration: const Duration(minutes: 30),
        );
        final tasks = [task];
        final completed = <Task>[];
        Future<void> complete(Task value) async => completed.add(value);
        final view = calendar
            ? CalendarView(
                tasks: tasks,
                events: [],
                onTaskCompleted: complete,
                onTaskDeleted: (_) async {},
                onEventDeleted: (_) async {},
              )
            : ProfileView(
                tasks: tasks,
                events: [],
                onTaskCompleted: complete,
                onTaskDeleted: (_) async {},
                onEventDeleted: (_) async {},
                onTaskAdded: (_) async {},
                onEventAdded: (_) async {},
              );
        await tester.pumpWidget(MaterialApp(home: Scaffold(body: view)));
        await tester.pumpAndSettle();
        for (final action in ['Cancel', 'Complete']) {
          await tester.tap(find.text('Read'));
          await tester.pumpAndSettle();
          expect(
            find.textContaining(
              calendar ? 'Mark "Read"' : 'Did you really complete "Read"',
            ),
            findsOneWidget,
          );
          await tester.tap(find.text(action));
          await tester.pumpAndSettle();
          expect(completed, action == 'Cancel' ? [] : [task]);
          // The parent leaves the item intact if the server rejects completion.
          expect(tasks, [task]);
        }
      },
    );
  }

  testWidgets(
    'failed button and swipe deletes leave tasks and events visible',
    (tester) async {
      final tasks = [
        Task(
          name: 'Read',
          dueDate: DateTime.now(),
          importance: TaskImportance.low,
          estimatedDuration: const Duration(hours: 1),
        ),
      ];
      final events = [
        Event(name: 'Lecture', eventDate: DateTime.now(), profileId: 'user'),
      ];
      final attempted = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ProfileView(
              tasks: tasks,
              events: events,
              onTaskAdded: (_) async {},
              onEventAdded: (_) async {},
              onTaskCompleted: (_) async {},
              onTaskDeleted: (task) async => attempted.add(task.name),
              onEventDeleted: (event) async => attempted.add(event.name),
            ),
          ),
        ),
      );
      for (final name in ['Read', 'Lecture']) {
        if (name == 'Lecture') {
          await tester.tap(find.text('Events'));
          await tester.pumpAndSettle();
        }
        await tester.tap(find.byIcon(Icons.delete_outline));
        await tester.pumpAndSettle();
        expect(find.text(name), findsOneWidget);
        await tester.drag(find.text(name), const Offset(-600, 0));
        await tester.pumpAndSettle();
        expect(find.text(name), findsOneWidget);
      }
      expect(attempted, ['Read', 'Read', 'Lecture', 'Lecture']);
    },
  );

  for (final editing in [true, false]) {
    for (final isTask in [true, false]) {
      final mode = editing ? 'edit' : 'create';
      final item = isTask ? 'task' : 'event';
      testWidgets('$mode $item preserves date range and time', (tester) async {
        await tester.binding.setSurfaceSize(const Size(850, 1100));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final now = DateTime.now();
        final date = DateTime(now.year, now.month, now.day, 13, 15);
        final view = switch ((editing, isTask)) {
          (false, true) => const AddTaskView(),
          (false, false) => const AddEventView(profileId: 'user'),
          (true, true) => EditTaskDialog(
            task: Task(
              name: 'Read',
              dueDate: date,
              importance: TaskImportance.high,
              estimatedDuration: const Duration(minutes: 20),
            ),
          ),
          (true, false) => EditEventDialog(
            event: Event(name: 'Meet', eventDate: date, profileId: 'user'),
          ),
        };
        await tester.pumpWidget(MaterialApp(home: Scaffold(body: view)));
        final dateButton = editing
            ? find.byIcon(Icons.calendar_today)
            : find.byType(TextButton).first;
        await tester.tap(dateButton);
        await tester.pumpAndSettle();
        final picker = tester.widget<DatePickerDialog>(
          find.byType(DatePickerDialog),
        );
        expect(
          picker.firstDate,
          editing
              ? DateTime(isTask ? 2020 : now.year - 1)
              : DateUtils.dateOnly(now.subtract(const Duration(days: 365))),
        );
        expect(
          picker.lastDate,
          editing
              ? DateTime(now.year + 5)
              : DateUtils.dateOnly(now.add(const Duration(days: 730))),
        );
        expect(picker.initialDate, DateUtils.dateOnly(date));
        await tester.tap(
          find.descendant(
            of: find.byType(DatePickerDialog),
            matching: find.text('Cancel'),
          ),
        );
        await tester.pumpAndSettle();
        final timeButton = editing
            ? find.byIcon(Icons.access_time)
            : find.byType(TextButton).last;
        await tester.tap(timeButton);
        await tester.pumpAndSettle();
        final timePicker = tester.widget<TimePickerDialog>(
          find.byType(TimePickerDialog),
        );
        if (editing) {
          expect(timePicker.initialTime, const TimeOfDay(hour: 13, minute: 15));
        }
      });
    }
  }
}
