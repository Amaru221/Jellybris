// The flutter_background_service plugin only implements Android and iOS.
// Calling it on Windows/Linux/macOS throws MissingPluginException, so every
// call goes through this small compatibility layer.

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_background_service/flutter_background_service.dart';

class BackgroundServiceCompat {
  static bool get _supported =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  static void foreground() => _invoke('setAsForeground');

  static void background() => _invoke('setAsBackground');

  static void _invoke(String method) {
    if (!_supported) return;
    try {
      FlutterBackgroundService().invoke(method);
    } catch (e) {
      debugPrint('Background service unavailable: $e');
    }
  }
}
