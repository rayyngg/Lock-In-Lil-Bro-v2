import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:uuid/uuid.dart';

class DeviceService {
  static const FlutterSecureStorage _storage = FlutterSecureStorage();
  static const String _deviceIdKey = 'lock_in_lil_bro_device_id';

  static Future<String> getOrCreateDeviceId() async {
    final existingDeviceId = await _storage.read(key: _deviceIdKey);

    if (existingDeviceId != null && existingDeviceId.isNotEmpty) {
      return existingDeviceId;
    }

    final newDeviceId = const Uuid().v4();

    await _storage.write(
      key: _deviceIdKey,
      value: newDeviceId,
    );

    return newDeviceId;
  }

  static String get platform {
    if (kIsWeb) return 'web';
    if (Platform.isAndroid) return 'android';
    if (Platform.isIOS) return 'ios';
    if (Platform.isMacOS) return 'macos';
    if (Platform.isWindows) return 'windows';
    if (Platform.isLinux) return 'linux';

    return 'unknown';
  }
}