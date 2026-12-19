import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:lock_in_lil_bro/services/auth_service.dart';
import 'package:lock_in_lil_bro/services/big_bro_task_service.dart';
import 'package:lock_in_lil_bro/services/bro_insight_service.dart';
import 'package:lock_in_lil_bro/services/device_service.dart';
import 'package:lock_in_lil_bro/services/event_repository.dart';
import 'package:lock_in_lil_bro/services/profile_service.dart';
import 'package:lock_in_lil_bro/services/task_repository.dart';
import '../support/test_backend.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final server = TestBackend();
  setUpAll(server.initialize);
  tearDownAll(() => Supabase.instance.dispose());
  tearDown(() async {
    server.reject = null;
    if (AuthService.currentSession != null) await AuthService.signOut();
    expect(server.unexpected, isEmpty);
    server.requests.clear();
  });

  test('a signed-out account cannot view schedules or submit a plan', () async {
    expect(await TaskRepository().fetchTasks(), isEmpty);
    expect(await EventRepository().fetchEvents(), isEmpty);
    expect(await ProfileService.fetchCurrentProfile(), isNull);
    await expectLater(BroInsightService().fetchBroInsight(), throwsException);
    await expectLater(
      BigBroTaskService().insertGeneratedSubtasks(
        subtasks: [
          {'title': 'Task', 'due_date': '2030-01-01'},
        ],
        finalDueDate: DateTime.now().add(const Duration(days: 1)),
      ),
      throwsException,
    );
    expect(server.requests, isEmpty);
  });

  test('a rejected login never creates a profile or session', () async {
    server.reject = 'POST /auth/v1/token';
    await expectLater(
      AuthService.signIn(email: TestBackend.email, password: 'rejected'),
      throwsA(isA<AuthException>()),
    );
    expect(AuthService.currentSession, isNull);
    expect(server.requests, isEmpty);
  });

  test(
    'registration tags a stable device and profile changes survive a refetch',
    () async {
      final profile = await AuthService.signUp(
        email: TestBackend.email,
        password: 'test-only',
        username: '  Taylor  ',
      );
      expect(profile.username, 'Taylor');
      expect(profile.currentDeviceId, isNotEmpty);
      expect(
        profile.currentDeviceId,
        await DeviceService.getOrCreateDeviceId(),
      );
      expect(
        server.requests.where((r) => r.url.path.endsWith('/user_devices')),
        hasLength(1),
      );
      await ProfileService.updateUsername('  Sam ');
      expect((await ProfileService.fetchCurrentProfile())?.username, 'Sam');
      await expectLater(ProfileService.updateUsername('  '), throwsException);
      expect(server.profile['username'], 'Sam');
      expect(server.requests.where((r) => r.method == 'PATCH'), hasLength(1));
    },
  );

  test(
    'avatar upload and removal use the same account-specific storage path',
    () async {
      await server.signIn();
      final updated = await ProfileService.updateAvatar(
        'assets/images/lock_leaf_logo.png',
      );
      final path = updated.avatarPath!;
      expect(path, startsWith('${TestBackend.userId}/avatar_'));
      expect(path, endsWith('.png'));
      expect(updated.avatarUrl, endsWith('/object/public/avatars/$path'));
      final upload = server.requests.first;
      expect(upload.url.path, '/storage/v1/object/avatars/$path');
      expect(
        latin1.decode(upload.bodyBytes).toLowerCase(),
        contains('content-type: image/png'),
      );
      final removed = await ProfileService.removeAvatar();
      expect(removed.avatarUrl, isNull);
      expect(removed.avatarPath, isNull);
      final deletion = server.requests.singleWhere((r) => r.method == 'DELETE');
      expect(jsonDecode(deletion.body), {
        'prefixes': [path],
      });
    },
  );
}
