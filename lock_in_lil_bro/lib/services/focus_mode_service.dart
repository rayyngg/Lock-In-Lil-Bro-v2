import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class FocusModeService {
  static const MethodChannel _channel = MethodChannel(
    'lock_in_lil_bro/focus_mode',
  );

  static Future<bool> hasDndPermission() async {
    if (defaultTargetPlatform != TargetPlatform.android) return false;

    final result = await _channel.invokeMethod<bool>('hasDndPermission');
    return result ?? false;
  }

  static Future<void> openDndSettings() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;

    await _channel.invokeMethod('openDndSettings');
  }

  static Future<int?> enableDnd() async {
    if (defaultTargetPlatform != TargetPlatform.android) return null;

    final previousFilter = await _channel.invokeMethod<int>('enableDnd');
    return previousFilter;
  }

  static Future<void> disableDnd({int? previousFilter}) async {
    if (defaultTargetPlatform != TargetPlatform.android) return;

    await _channel.invokeMethod('disableDnd', {
      'previousFilter': previousFilter,
    });
  }

  static Future<void> startLockTask() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;

    await _channel.invokeMethod('startLockTask');
  }

  static Future<void> stopLockTask() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;

    await _channel.invokeMethod('stopLockTask');
  }
}
