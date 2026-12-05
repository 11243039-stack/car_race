import 'dart:js_interop';

import 'package:web/web.dart' as web;

// These functions are defined in web/index.html.
@JS('askMotionPermission')
external JSPromise<JSString> _askMotionPermission();

@JS('startTilt')
external void _startTilt();

@JS('readTilt')
external JSArray<JSNumber> _readTilt();

class TiltReading {
  const TiltReading(this.x, this.y, this.z, this.angle, this.count);
  final double x;
  final double y;
  final double z;

  /// Screen rotation in degrees: 0 portrait, 90 or -90 landscape.
  final double angle;

  /// Number of motion events received so far (0 = no sensor).
  final int count;
}

class Browser {
  /// Must be called straight from a tap handler so Safari shows its prompt.
  static Future<String> requestMotion() async {
    try {
      final r = (await _askMotionPermission().toDart).toDart;
      _startTilt();
      return r;
    } catch (e) {
      try {
        _startTilt();
      } catch (_) {}
      return 'error: $e';
    }
  }

  static TiltReading readTilt() {
    try {
      final v = _readTilt().toDart.map((n) => n.toDartDouble).toList();
      return TiltReading(v[0], v[1], v[2], v[3], v[4].round());
    } catch (_) {
      return const TiltReading(0, 0, 0, 0, 0);
    }
  }

  static String? load(String key) {
    try {
      return web.window.localStorage.getItem(key);
    } catch (_) {
      return null;
    }
  }

  static void save(String key, String value) {
    try {
      web.window.localStorage.setItem(key, value);
    } catch (_) {}
  }
}
