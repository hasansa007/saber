import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:logging/logging.dart';

enum ApplePencilGesture { tap, squeeze }

enum ApplePencilHaptic { alignment, pathCompleted }

class ApplePencilEvent {
  const new(this.gesture, {this.isIgnored = false, this.location});

  final ApplePencilGesture gesture;

  /// Whether the user turned this gesture off in the iPadOS settings.
  final bool isIgnored;

  /// Where the pencil was hovering, in global logical pixels.
  /// Null if it was out of range, or the iPad doesn't support hover.
  final Offset? location;
}

/// Receives Apple Pencil gestures from `ios/Runner/PencilInteractionPlugin.swift`.
///
/// [events] never emits anything on other platforms.
abstract final class ApplePencil {
  static final log = Logger('ApplePencil');

  @visibleForTesting
  static const channel = MethodChannel('saber/pencil');

  /// Whether this is an iPad or iPhone app, i.e. not the web app.
  static bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  static final _controller = StreamController<ApplePencilEvent>.broadcast(
    onListen: _attach,
    onCancel: _detach,
  );

  /// The gestures are only intercepted while this has a listener.
  static Stream<ApplePencilEvent> get events => _controller.stream;

  static void _attach() {
    if (!isSupported) return;
    channel.setMethodCallHandler(_onMethodCall);
    _invoke('attach');
  }

  static void _detach() {
    if (!isSupported) return;
    channel.setMethodCallHandler(null);
    _invoke('detach');
  }

  /// Plays a haptic in the Apple Pencil Pro.
  /// [location] is in global logical pixels.
  static void playHaptic(ApplePencilHaptic haptic, Offset location) {
    if (!isSupported) return;
    _invoke('haptic', {
      'type': haptic.name,
      'x': location.dx,
      'y': location.dy,
    });
  }

  static void _invoke(String method, [Object? arguments]) async {
    try {
      await channel.invokeMethod<Object?>(method, arguments);
    } on MissingPluginException {
      log.warning('Apple Pencil plugin is missing');
    } on PlatformException catch (e) {
      log.warning('Failed to $method Apple Pencil interaction', e);
    }
  }

  static Future<void> _onMethodCall(MethodCall call) async {
    final gesture = ApplePencilGesture.values.asNameMap()[call.method];
    if (gesture == null) throw MissingPluginException();

    final arguments = call.arguments as Map;
    final x = arguments['x'] as double?;
    final y = arguments['y'] as double?;
    _controller.add(
      ApplePencilEvent(
        gesture,
        isIgnored: arguments['isIgnored'] as bool,
        location: x != null && y != null ? Offset(x, y) : null,
      ),
    );
  }
}
