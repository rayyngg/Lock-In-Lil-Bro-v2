import 'dart:io';
import 'dart:math';

import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:lock_in_lil_bro/models/local_user_profile.dart';

class LocalProfileService {
  static const String _usernameKey = 'local_profile_username';
  static const String _profileImagePathKey = 'local_profile_image_path';

  static Future<LocalUserProfile> loadProfile() async {
    final prefs = await SharedPreferences.getInstance();

    String? username = prefs.getString(_usernameKey);

    if (username == null || username.trim().isEmpty) {
      username = _generateDefaultUsername();

      await prefs.setString(_usernameKey, username);
    }

    String? profileImagePath = prefs.getString(_profileImagePathKey);

    if (profileImagePath != null && profileImagePath.isNotEmpty) {
      final file = File(profileImagePath);

      if (!await file.exists()) {
        profileImagePath = null;
        await prefs.remove(_profileImagePathKey);
      }
    }

    return LocalUserProfile(
      username: username,
      profileImagePath: profileImagePath,
    );
  }

  static Future<LocalUserProfile> updateUsername(String username) async {
    final cleanedUsername = username.trim();

    if (cleanedUsername.isEmpty) {
      throw Exception('Username cannot be empty.');
    }

    final prefs = await SharedPreferences.getInstance();

    await prefs.setString(_usernameKey, cleanedUsername);

    final currentProfile = await loadProfile();

    return currentProfile.copyWith(
      username: cleanedUsername,
    );
  }

  static Future<LocalUserProfile> updateProfileImageFromPath(
    String pickedImagePath,
  ) async {
    final prefs = await SharedPreferences.getInstance();

    final documentsDirectory = await getApplicationDocumentsDirectory();

    final extension = _getFileExtension(pickedImagePath);

    final newImagePath =
        '${documentsDirectory.path}/profile_picture_${DateTime.now().millisecondsSinceEpoch}$extension';

    final copiedImage = await File(pickedImagePath).copy(newImagePath);

    final oldImagePath = prefs.getString(_profileImagePathKey);

    if (oldImagePath != null && oldImagePath.isNotEmpty) {
      final oldFile = File(oldImagePath);

      if (await oldFile.exists()) {
        try {
          await oldFile.delete();
        } catch (_) {
          // Ignore old file delete errors.
        }
      }
    }

    await prefs.setString(_profileImagePathKey, copiedImage.path);

    final currentProfile = await loadProfile();

    return currentProfile.copyWith(
      profileImagePath: copiedImage.path,
    );
  }

  static Future<LocalUserProfile> removeProfileImage() async {
    final prefs = await SharedPreferences.getInstance();

    final oldImagePath = prefs.getString(_profileImagePathKey);

    if (oldImagePath != null && oldImagePath.isNotEmpty) {
      final oldFile = File(oldImagePath);

      if (await oldFile.exists()) {
        try {
          await oldFile.delete();
        } catch (_) {
          // Ignore delete errors.
        }
      }
    }

    await prefs.remove(_profileImagePathKey);

    final currentProfile = await loadProfile();

    return currentProfile.copyWith(
      clearProfileImage: true,
    );
  }

  static String _generateDefaultUsername() {
    final randomNumber = Random().nextInt(9000) + 1000;

    return 'LilBro$randomNumber';
  }

  static String _getFileExtension(String path) {
    final dotIndex = path.lastIndexOf('.');

    if (dotIndex == -1) {
      return '.jpg';
    }

    return path.substring(dotIndex);
  }
}