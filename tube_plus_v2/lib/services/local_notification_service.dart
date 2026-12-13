import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class LocalNotificationService {
  static const _channel = MethodChannel('com.tubepulse/notifications');

  Future<void> showOfflineSaved({
    required String title,
    required String body,
  }) async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<void>('showOfflineSaved', {
        'title': title,
        'body': body,
      });
    } on MissingPluginException {
      // Ignore in headless tests or unsupported platforms.
    } on PlatformException {
      // Ignore if notification permission wasn't granted on Android 13+.
    }
  }
}
