import 'dart:io';
import 'dart:math';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:lock_in_lil_bro/models/app_user_profile.dart';
import 'package:lock_in_lil_bro/services/device_service.dart';

class AuthService {
  static final SupabaseClient _client = Supabase.instance.client;

  static Session? get currentSession => _client.auth.currentSession;

  static User? get currentUser => _client.auth.currentUser;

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

    String? avatarUrl;
    String? avatarPath;

    if (avatarImagePath != null && avatarImagePath.isNotEmpty) {
      final uploadResult = await _uploadAvatar(
        userId: user.id,
        imagePath: avatarImagePath,
      );

      avatarUrl = uploadResult.avatarUrl;
      avatarPath = uploadResult.avatarPath;
    }

    final row = await _client
        .from('profiles')
        .upsert({
          'id': user.id,
          'email': user.email ?? cleanedEmail,
          'username': cleanedUsername,
          'avatar_url': avatarUrl,
          'avatar_path': avatarPath,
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

  static Future<_AvatarUploadResult> _uploadAvatar({
    required String userId,
    required String imagePath,
  }) async {
    final extension = _getExtension(imagePath);

    final avatarPath =
        '$userId/avatar_${DateTime.now().millisecondsSinceEpoch}$extension';

    final contentType = _contentTypeForExtension(extension);

    await _client.storage
        .from('avatars')
        .upload(
          avatarPath,
          File(imagePath),
          fileOptions: FileOptions(upsert: true, contentType: contentType),
        );

    final avatarUrl = _client.storage.from('avatars').getPublicUrl(avatarPath);

    return _AvatarUploadResult(avatarUrl: avatarUrl, avatarPath: avatarPath);
  }

  static String _generateDefaultUsername() {
    final randomNumber = Random().nextInt(9000) + 1000;

    return 'LilBro$randomNumber';
  }

  static String _getExtension(String path) {
    final dotIndex = path.lastIndexOf('.');

    if (dotIndex == -1) {
      return '.jpg';
    }

    return path.substring(dotIndex).toLowerCase();
  }

  static String _contentTypeForExtension(String extension) {
    switch (extension.toLowerCase()) {
      case '.png':
        return 'image/png';
      case '.webp':
        return 'image/webp';
      case '.jpg':
      case '.jpeg':
      default:
        return 'image/jpeg';
    }
  }
}

class _AvatarUploadResult {
  final String avatarUrl;
  final String avatarPath;

  const _AvatarUploadResult({
    required this.avatarUrl,
    required this.avatarPath,
  });
}
