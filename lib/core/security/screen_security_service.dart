import 'package:flutter/services.dart';

/// Controls Android WindowManager.LayoutParams.FLAG_SECURE via MainActivity.kt
/// to block screenshots, screen recording, and recents-switcher previews.
class ScreenSecurityService {
  static const MethodChannel _channel = MethodChannel('com.saakhbahi.app/security');

  Future<void> setScreenshotBlocked(bool blocked) async {
    try {
      await _channel.invokeMethod<bool>(
        'setScreenshotBlocked',
        <String, dynamic>{'blocked': blocked},
      );
    } on MissingPluginException {
      // Safe no-op during widget tests or non-Android environments.
    } on PlatformException {
      // Keep app operational even if platform denies flag toggle.
    }
  }
}
