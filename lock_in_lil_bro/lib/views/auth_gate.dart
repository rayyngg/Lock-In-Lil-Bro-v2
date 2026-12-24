import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:lock_in_lil_bro/services/auth_service.dart';
import 'package:lock_in_lil_bro/services/calendar_cosmetic_service.dart';
import 'package:lock_in_lil_bro/services/task_reminder_service.dart';
import 'package:lock_in_lil_bro/views/login_view.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({super.key, required this.authenticatedChild});

  final Widget authenticatedChild;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  Session? _session;
  StreamSubscription<AuthState>? _authSubscription;

  @override
  void initState() {
    super.initState();

    _session = AuthService.currentSession;

    if (_session != null) unawaited(_syncAccount(_session!.user.id));
    _authSubscription = AuthService.authStateChanges.listen((event) async {
      final session = event.session;
      if (_session?.user.id == session?.user.id) return;
      if (_session != null) {
        unawaited(TaskReminderService.instance.clearAccount());
      }
      setState(() => _session = session);
      await CalendarCosmeticService.loadCachedTheme();
      if (mounted && session != null && session.user.id == _session?.user.id) {
        await _syncAccount(session.user.id);
      }
    });
  }

  Future<void> _syncAccount(String account) async {
    try {
      await AuthService.ensureProfileAndDevice();
      if (mounted && AuthService.currentSession?.user.id == account) {
        await CalendarCosmeticService.inventory();
      }
    } catch (error) {
      debugPrint(
        'Keeping cached theme while account sync is unavailable: $error',
      );
    }
  }

  @override
  void dispose() {
    _authSubscription?.cancel();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_session == null) {
      return const LoginView();
    }

    return KeyedSubtree(
      key: ValueKey(_session!.user.id),
      child: widget.authenticatedChild,
    );
  }
}
