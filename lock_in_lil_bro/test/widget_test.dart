import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:lock_in_lil_bro/views/create_account_view.dart';
import 'package:lock_in_lil_bro/views/login_view.dart';

void main() {
  for (final creating in [false, true]) {
    final action = creating ? 'Create account' : 'Log in';
    testWidgets('$action keeps its password rules and visibility toggle', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(800, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          home: creating ? const CreateAccountView() : const LoginView(),
        ),
      );
      final fields = find.byType(TextField);
      final password = fields.last;
      await tester.enterText(fields.first, 'missing-at');
      await tester.enterText(password, 'short');
      expect(tester.widget<TextField>(password).obscureText, isTrue);
      await tester.tap(find.byIcon(Icons.visibility));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(password).obscureText, isFalse);
      expect(tester.widget<TextField>(password).controller!.text, 'short');
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
      expect(find.text('Please enter a valid email.'), findsOneWidget);
      expect(
        find.text('Password must be at least 6 characters.'),
        creating ? findsOneWidget : findsNothing,
      );
    });
  }
}
