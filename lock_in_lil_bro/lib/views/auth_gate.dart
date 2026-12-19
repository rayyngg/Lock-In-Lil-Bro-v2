import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:lock_in_lil_bro/services/auth_service.dart';
import 'package:lock_in_lil_bro/views/login_view.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({
    super.key,
    required this.authenticatedChild,
  });

  final Widget authenticatedChild;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  Session? _session;
  StreamSubscription<AuthState>? _authSubscription;
  bool _isCheckingSession = true;

  @override
  void initState() {
    super.initState();

    _session = AuthService.currentSession;
    _isCheckingSession = false;

    if (_session != null) {
      AuthService.ensureProfileAndDevice();
    }

    _authSubscription = AuthService.authStateChanges.listen((authState) async {
      final session = authState.session;

      if (session != null) {
        try {
          await AuthService.ensureProfileAndDevice();
        } catch (error) {
          debugPrint('Could not ensure profile/device: $error');
        }
      }

      if (!mounted) return;

      setState(() {
        _session = session;
      });
    });
  }

  @override
  void dispose() {
    _authSubscription?.cancel();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isCheckingSession) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (_session == null) {
      return const LoginView();
    }

    return widget.authenticatedChild;
  }
}