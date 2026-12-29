import 'dart:math';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:lock_in_lil_bro/models/app_user_profile.dart';
import 'package:lock_in_lil_bro/services/avatar_storage.dart';
import 'package:lock_in_lil_bro/services/device_service.dart';

class AuthService {
  static final SupabaseClient _client = Supabase.instance.client;
  static final _profileSyncs = <String, Future<AppUserProfile>>{};

  static Session? get currentSession => _client.auth.currentSession;

  static Stream<AuthState> get authStateChanges =>
      _client.auth.onAuthStateChange;

  static Future<AppUserProfile> signIn({
    required String email,
    required String password,
  }) async {
    final response = await _client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );

    final user = response.user;

    if (user == null) {
      throw Exception('Login failed. No user returned.');
    }

    return ensureProfileAndDevice();
  }

  static Future<AppUserProfile> signUp({
    required String email,
    required String password,
    required String username,
    String? avatarImagePath,
  }) async {
    final cleanedEmail = email.trim();
    final cleanedUsername = username.trim();

    if (cleanedUsername.isEmpty) {
      throw Exception('Username cannot be empty.');
    }

    final response = await _client.auth.signUp(
      email: cleanedEmail,
      password: password,
      data: {'username': cleanedUsername},
    );

    final user = response.user;
    final session = response.session;

    if (user == null) {
      throw Exception('Account creation failed. No user returned.');
    }

    if (session == null) {
      throw Exception(
        'Account created, but email confirmation is required. Please confirm your email, then log in.',
      );
    }

    final deviceId = await DeviceService.getOrCreateDeviceId();

    final avatar = avatarImagePath != null && avatarImagePath.isNotEmpty
        ? await uploadAvatar(_client, user.id, avatarImagePath)
        : null;

    final row = await _client
        .from('profiles')
        .upsert({
          'id': user.id,
          'email': user.email ?? cleanedEmail,
          'username': cleanedUsername,
          'avatar_url': avatar?.url,
          'avatar_path': avatar?.path,
          'current_device_id': deviceId,
        })
        .select()
        .single();

    await _tagDevice(userId: user.id, deviceId: deviceId);

    return AppUserProfile.fromMap(Map<String, dynamic>.from(row));
  }

  static Future<AppUserProfile> ensureProfileAndDevice() async {
    final user = _client.auth.currentUser;

    if (user == null) {
      throw Exception('No logged-in user.');
    }

    // Sign-in and AuthGate can receive the same auth event concurrently.
    // Share only the pending operation, never a cached profile or balance.
    return _profileSyncs.putIfAbsent(
      user.id,
      () => _syncProfile(user).whenComplete(() {
        _profileSyncs.remove(user.id);
      }),
    );
  }

  static Future<AppUserProfile> _syncProfile(User user) async {
    final deviceId = await DeviceService.getOrCreateDeviceId();
    final existingProfile = await _client
        .from('profiles')
        .select()
        .eq('id', user.id)
        .maybeSingle();

    Map<String, dynamic> row;

    if (existingProfile == null) {
      final generatedUsername = _generateDefaultUsername();

      row = await _client
          .from('profiles')
          .insert({
            'id': user.id,
            'email': user.email,
            'username': generatedUsername,
            'current_device_id': deviceId,
          })
          .select()
          .single();
    } else {
      final existingUsername = existingProfile['username'] as String?;
      final cleanedUsername = existingUsername?.trim();
      final username = cleanedUsername == null || cleanedUsername.isEmpty
          ? _generateDefaultUsername()
          : cleanedUsername;

      row = await _client
          .from('profiles')
          .update({
            'email': user.email,
            'username': username,
            'current_device_id': deviceId,
          })
          .eq('id', user.id)
          .select()
          .single();
    }

    await _tagDevice(userId: user.id, deviceId: deviceId);

    return AppUserProfile.fromMap(Map<String, dynamic>.from(row));
  }

  static Future<void> signOut() async {
    await _client.auth.signOut();
  }

  static Future<void> _tagDevice({
    required String userId,
    required String deviceId,
  }) async {
    await _client.from('user_devices').upsert({
      'user_id': userId,
      'device_id': deviceId,
      'platform': DeviceService.platform,
      'last_login_at': DateTime.now().toUtc().toIso8601String(),
    }, onConflict: 'user_id,device_id');
  }

  static String _generateDefaultUsername() {
    final randomNumber = Random().nextInt(9000) + 1000;

    return 'LilBro$randomNumber';
  }
}
