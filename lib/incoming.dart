import 'package:flutter/services.dart';

/// Text handed to the app by Android: the Share sheet ("ShadowText") or the
/// text-selection menu ("Decode with ShadowText"). Backed by `MainActivity`.
class IncomingText {
  IncomingText._();

  static const _channel = MethodChannel('shadowtext/intent');

  /// Text that launched the app, if any (returned once).
  static Future<String?> initial() async {
    try {
      return await _channel.invokeMethod<String>('getInitialText');
    } catch (_) {
      return null;
    }
  }

  /// Calls [onText] when the already-running app receives new shared text.
  static void listen(void Function(String text) onText) {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onText' && call.arguments is String) {
        onText(call.arguments as String);
      }
    });
  }
}
