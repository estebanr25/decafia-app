import 'package:flutter/foundation.dart';

/// Minimal logger: prints in debug and profile builds, silent in release.
/// Profile builds keep it so on-device timings can be read with `adb logcat`.
void appLog(String tag, String message) {
  if (kReleaseMode) return;
  debugPrint('[$tag] $message');
}
