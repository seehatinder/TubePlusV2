import 'package:flutter/foundation.dart';

/// Structured logcat logger (prints under Flutter's stdout/I/flutter tag).
/// Filter in adb logcat with: `adb logcat -s flutter` or grep for `[TubePulse]`.
abstract final class AppLogger {
  static void info(String tag, String message) {
    debugPrint('[TubePulse][$tag] $message');
  }

  static void error(
    String tag,
    String message, [
    Object? error,
    StackTrace? stackTrace,
  ]) {
    final buffer = StringBuffer('[TubePulse][ERROR][$tag] $message');
    if (error != null) {
      buffer.write(' | error=${error.runtimeType}: $error');
    }
    debugPrint(buffer.toString());
    if (stackTrace != null) {
      debugPrint('[TubePulse][STACK][$tag]\n$stackTrace');
    }
  }
}
