import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:lock_in_lil_bro/models/app_user_profile.dart';

class ProfileService {
  static final SupabaseClient _client = Supabase.instance.client;

  static Future<AppUserProfile?> fetchCurrentProfile() async {
    final user = _client.auth.currentUser;

    if (user == null) {
      return null;
    }

    final row = await _client
        .from('profiles')
        .select()
        .eq('id', user.id)
        .maybeSingle();

    if (row == null) {
      return null;
    }

    return AppUserProfile.fromMap(Map<String, dynamic>.from(row));
  }

  static Future<AppUserProfile> updateUsername(String username) async {
    final user = _client.auth.currentUser;

    if (user == null) {
      throw Exception('No logged-in user.');
    }

    final cleanedUsername = username.trim();

    if (cleanedUsername.isEmpty) {
      throw Exception('Username cannot be empty.');
    }

    final row = await _client
        .from('profiles')
        .update({
          'username': cleanedUsername,
        })
        .eq('id', user.id)
        .select()
        .single();

    return AppUserProfile.fromMap(Map<String, dynamic>.from(row));
  }

  static Future<AppUserProfile> updateAvatar(String imagePath) async {
    final user = _client.auth.currentUser;

    if (user == null) {
      throw Exception('No logged-in user.');
    }

    final extension = _getExtension(imagePath);
    final avatarPath =
        '${user.id}/avatar_${DateTime.now().millisecondsSinceEpoch}$extension';

    final contentType = _contentTypeForExtension(extension);

    await _client.storage.from('avatars').upload(
          avatarPath,
          File(imagePath),
          fileOptions: FileOptions(
            upsert: true,
            contentType: contentType,
          ),
        );

    final avatarUrl = _client.storage.from('avatars').getPublicUrl(avatarPath);

    final row = await _client
        .from('profiles')
        .update({
          'avatar_url': avatarUrl,
          'avatar_path': avatarPath,
        })
        .eq('id', user.id)
        .select()
        .single();

    return AppUserProfile.fromMap(Map<String, dynamic>.from(row));
  }

  static Future<AppUserProfile> removeAvatar() async {
    final user = _client.auth.currentUser;

    if (user == null) {
      throw Exception('No logged-in user.');
    }

    final currentProfile = await fetchCurrentProfile();

    final avatarPath = currentProfile?.avatarPath;

    if (avatarPath != null && avatarPath.isNotEmpty) {
      try {
        await _client.storage.from('avatars').remove([avatarPath]);
      } catch (_) {
        // Ignore storage delete errors.
      }
    }

    final row = await _client
        .from('profiles')
        .update({
          'avatar_url': null,
          'avatar_path': null,
        })
        .eq('id', user.id)
        .select()
        .single();

    return AppUserProfile.fromMap(Map<String, dynamic>.from(row));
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