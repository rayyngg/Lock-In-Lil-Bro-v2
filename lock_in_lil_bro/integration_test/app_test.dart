import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:lock_in_lil_bro/main.dart';
import 'package:lock_in_lil_bro/services/calendar_cosmetic_service.dart';
import 'package:lock_in_lil_bro/services/focus_mode_service.dart';
import 'package:lock_in_lil_bro/services/task_reminder_service.dart';
import '../test/support/test_backend.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'sign in, create and complete a task across tabs, then sign out',
    (tester) async {
      if (Platform.isIOS) {
        // Check native plugin wiring before installing the in-memory backend.
        const storage = FlutterSecureStorage();
        const key = 'integration_test_keychain_probe';
        try {
          await storage.write(key: key, value: 'synthetic');
          expect(await storage.read(key: key), 'synthetic');
        } finally {
          await storage.delete(key: key);
        }
        await FocusModeService.isGuidedAccessActive();
        await FocusModeService.setFocusActive(true);
        await FocusModeService.setFocusActive(false);
        await TaskReminderService.instance.initialize(prompt: false);
      }
      final server = TestBackend();
      await server.initialize();
      // No local preferences, but this account has already equipped a color.
      server.owned.add('blue');
      server.equipped = 'blue';
      addTearDown(() => Supabase.instance.dispose());

      Future<void> tap(Finder target) async {
        expect(
          target,
          findsOneWidget,
          reason: tester
              .widgetList<Text>(find.byType(Text))
              .map((w) => w.data)
              .join(' | '),
        );
        if (target.hitTestable().evaluate().isEmpty) {
          await tester.ensureVisible(target);
        }
        await tester.pumpAndSettle();
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      await tester.pumpWidget(const MyApp());
      await tester.pumpAndSettle();
      final fields = find.byType(TextField);
      await tester.enterText(fields.first, TestBackend.email);
      await tester.enterText(fields.last, 'test-only');
      await tap(find.text('Log in'));
      expect(find.text('Your tasks'), findsOneWidget);
      expect(CalendarCosmeticService.equippedId.value, 'blue');
      await tap(
        find.descendant(
          of: find
              .ancestor(of: find.text('Add Task'), matching: find.byType(Row))
              .first,
          matching: find.byIcon(Icons.add),
        ),
      );
      expect(find.text('Create new task'), findsOneWidget);
      await tester.enterText(fields.first, 'Study physics');
      await tester.enterText(fields.last, '2');
      await tester.pumpAndSettle();
      await tap(find.text('Save task'));
      expect(server.tasks.single['estimated_minutes'], 120);
      expect(find.text('Study physics'), findsOneWidget);
      await tap(find.text('Calendar'));
      await tap(find.text('Study physics'));
      await tap(find.text('Complete'));
      expect(server.tasks.single['is_completed'], isTrue);
      await tap(find.text('Profile'));
      expect(find.text('Study physics'), findsNothing);
      if (Platform.isIOS) {
        await tap(find.text('Focus'));
        await tap(find.text('Lock In'));
        expect(server.sessions, hasLength(1));
        await tap(find.text('Locked In'));
        expect(server.sessions.single['ended_at'], isNotNull);
        expect(find.textContaining('Disruptions: 0'), findsOneWidget);
      }
      await tap(find.byTooltip('Settings'));
      expect(find.text(TestBackend.email), findsOneWidget);
      await tap(find.byIcon(Icons.logout));
      await tap(find.widgetWithText(FilledButton, 'Log out'));
      expect(find.text('Log in'), findsOneWidget);
      expect(Supabase.instance.client.auth.currentUser, isNull);
      expect(CalendarCosmeticService.equippedId.value, 'green');
      expect(server.unexpected, isEmpty);
    },
  );
}
