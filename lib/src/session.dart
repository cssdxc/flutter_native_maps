import 'dart:async';

import 'package:flutter/services.dart';

import 'messages.g.dart';
import 'models.dart';
import 'scene.dart';

Future<void> _invoke(Future<void> Function() send) async {
  try {
    await send();
  } on PlatformException catch (error) {
    final code = switch (error.code) {
      'configuration' => MapErrorCode.configuration,
      'serviceUnavailable' => MapErrorCode.serviceUnavailable,
      'invalidViewport' => MapErrorCode.invalidViewport,
      'disposed' => MapErrorCode.disposed,
      _ => MapErrorCode.platform,
    };
    throw MapException(code, error.message ?? error.code);
  }
}

/// Bound to one view; the owning widget invalidates it on disposal.
/// Command completion means accepted, not that an animation has finished.
final class MapController {
  MapController._(this._host);
  final MapHost _host;
  bool _disposed = false;

  Future<void> _command(Future<void> Function() send) async {
    if (_disposed) {
      throw const MapException(MapErrorCode.disposed, 'Map view was disposed');
    }
    await _invoke(send);
  }

  Future<void> moveCamera(MapCamera camera) =>
      _command(() => _host.move(camera.toWire(), false));
  Future<void> animateCamera(MapCamera camera) =>
      _command(() => _host.move(camera.toWire(), true));

  /// Uniform padding in logical pixels. A single point preserves the zoom level.
  Future<void> fitBounds(
    GeoBounds bounds, {
    double padding = 0,
    bool animated = true,
  }) async {
    if (!padding.isFinite || padding < 0) {
      throw ArgumentError.value(padding, 'padding');
    }
    await _command(
      () => _host.fit(
        bounds.southWest.toWire(),
        bounds.northEast.toWire(),
        padding,
        animated,
      ),
    );
  }
}

/// Single writer: coalesce queued rebuilds, never diff against an unacknowledged patch.
final class MapSession {
  MapSession(this._host, this._onReady, this._onError)
    : _controller = MapController._(_host);
  final MapHost _host;
  final MapController _controller;
  final void Function(MapController) _onReady;
  final void Function(MapException) _onError;
  Scene? _pending;
  Scene? _applied;
  Scene? _failed;
  bool _initialized = false;
  bool _syncing = false;
  bool _ready = false;

  Future<void> start(MapCamera camera, Scene scene) async {
    _pending = scene;
    try {
      await _invoke(() => _host.initialize(camera.toWire()));
    } on MapException catch (error) {
      if (!_controller._disposed) _onError(error);
      return;
    }
    _initialized = true;
    await _flush();
  }

  void update(Scene scene) {
    if (_controller._disposed) return;
    _pending = scene;
    if (_initialized && !_syncing) unawaited(_flush());
  }

  Future<void> _flush() async {
    _syncing = true;
    try {
      while (!_controller._disposed && _pending != null) {
        final next = _pending!;
        _pending = null;
        // An error handler may rebuild its parent with the identical scene.
        // Never turn a persistent native failure into a rebuild/retry loop.
        if (_failed != null && next.diff(_failed) == null) continue;
        _failed = null;
        final patch = next.diff(_applied);
        try {
          if (patch != null) await _invoke(() => _host.apply(patch));
        } on MapException catch (error) {
          if (_controller._disposed) return;
          _applied = null;
          _failed = next;
          _onError(error);
          continue;
        }
        if (_controller._disposed) return;
        _applied = next;
        if (!_ready) {
          _ready = true;
          _onReady(_controller);
        }
      }
    } finally {
      _syncing = false;
    }
  }

  void dispose() {
    _controller._disposed = true;
    _pending = null;
    _applied = null;
    _failed = null;
  }
}
