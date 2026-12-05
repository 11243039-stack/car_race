import 'dart:js_interop';

import 'package:web/web.dart' as web;

// These functions are defined in web/index.html.
@JS('askMotionPermission')
external JSPromise<JSString> _askMotionPermission();

@JS('startTilt')
external void _startTilt();

@JS('readTilt')
external JSArray<JSNumber> _readTilt();

@JS('fsInfo')
external JSArray<JSNumber> _fsInfo();

@JS('toggleFullscreen')
external void _toggleFullscreen();

@JS('keepAwake')
external void _keepAwake(bool on);

@JS('getHideCount')
external double _getHideCount();

class FullscreenInfo {
  const FullscreenInfo(this.supported, this.active, this.standalone);
  final bool supported;
  final bool active;

  /// Opened from the Home Screen: already full screen.
  final bool standalone;
}

class TiltReading {
  const TiltReading(this.x, this.y, this.z, this.angle, this.count,
      {this.shakes = 0, this.flicks = 0, this.heading = -1, this.headingCount = 0});
  final double x;
  final double y;
  final double z;

  /// Screen rotation in degrees: 0 portrait, 90 or -90 landscape.
  final double angle;

  /// Number of motion events received so far (0 = no sensor).
  final int count;

  /// Shakes detected so far (accelerometer).
  final int shakes;

  /// Quick flicks of the top edge detected so far (gyroscope).
  final int flicks;

  /// Compass heading in degrees, or -1 when unknown.
  final double heading;

  /// Number of compass readings received (0 = no compass).
  final int headingCount;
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
      return TiltReading(v[0], v[1], v[2], v[3], v[4].round(),
          shakes: v[5].round(), flicks: v[6].round(), heading: v[7], headingCount: v[8].round());
    } catch (_) {
      return const TiltReading(0, 0, 0, 0, 0);
    }
  }

  static FullscreenInfo fullscreenInfo() {
    try {
      final v = _fsInfo().toDart.map((n) => n.toDartDouble).toList();
      return FullscreenInfo(v[0] > 0, v[1] > 0, v[2] > 0);
    } catch (_) {
      return const FullscreenInfo(false, false, false);
    }
  }

  /// Times the page was hidden or lost focus (changes = pause the race).
  static int hideCount() {
    try {
      return _getHideCount().round();
    } catch (_) {
      return 0;
    }
  }

  /// Keep the screen from dimming (during a race).
  static void keepAwake(bool on) {
    try {
      _keepAwake(on);
    } catch (_) {}
  }

  /// Must be called from a tap.
  static void toggleFullscreen() {
    try {
      _toggleFullscreen();
    } catch (_) {}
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
