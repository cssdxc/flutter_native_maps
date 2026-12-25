import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_native_maps/src/messages.g.dart';
import 'package:flutter_native_maps/src/scene.dart';
import 'package:flutter_native_maps/src/session.dart';
import 'package:flutter_native_maps/flutter_native_maps.dart';

final _point = GeoPoint(30, 40);
final _camera = MapCamera(center: _point, zoom: 10);
MapMarker _marker(String name, [GeoPoint? position]) =>
    MapMarker(id: MarkerId(name), position: position ?? _point);
Scene _scene(String id) => Scene(const MapOptions(), [_marker(id)], []);

class _Host extends MapHost {
  final patches = <WirePatch>[];
  final animations = <bool>[];
  Completer<void>? pauseInit;
  Completer<void>? pausePatch;
  PlatformException? failure;
  @override
  Future<void> initialize(WireCamera camera) async {
    await pauseInit?.future;
  }

  @override
  Future<void> apply(WirePatch patch) async {
    patches.add(patch);
    await pausePatch?.future;
    if (failure case final error?) throw error;
  }

  @override
  Future<void> move(WireCamera camera, bool animated) async {
    animations.add(animated);
  }

  @override
  Future<void> fit(
    WirePoint southWest,
    WirePoint northEast,
    double padding,
    bool animated,
  ) async {
    throw PlatformException(code: 'invalidViewport', message: 'no space');
  }
}

void main() {
  test('rejects invalid values even with assertions disabled', () {
    expect(() => GeoPoint(double.nan, 10), throwsArgumentError);
    expect(() => GeoPoint(0, 181), throwsArgumentError);
    expect(
      () => MapCamera(center: _point, zoom: double.infinity),
      throwsArgumentError,
    );
    expect(
      () => GeoBounds(southWest: _point, northEast: GeoPoint(10, 10)),
      throwsArgumentError,
    );
    expect(() => MarkerId(' '), throwsArgumentError);
    expect(
      () => MapPolyline(id: PolylineId('a'), points: [_point]),
      throwsArgumentError,
    );
    expect(
      () => Scene(const MapOptions(), [_marker('a'), _marker('a')], []),
      throwsArgumentError,
    );
  });

  test('immutable snapshots and typed identity keep unchanged overlays off the wire', () {
    final points = [_point, GeoPoint(33, 44)];
    final line = MapPolyline(id: PolylineId('a'), points: points);
    final markers = [_marker('a'), _marker('b')];
    final before = Scene(const MapOptions(), markers, [line]);
    final copy = Scene(
      const MapOptions(),
      [_marker('b'), _marker('a')],
      [MapPolyline(id: PolylineId('a'), points: points)],
    );
    points.clear();
    markers.clear();
    expect(copy.diff(before), isNull);
    expect(before.lines.values.single.points, hasLength(2));
    final after = Scene(const MapOptions(), [
      _marker('b', GeoPoint(1, 1)),
      _marker('c'),
    ], []);
    final patch = after.diff(before)!;
    expect(patch.options, isNull);
    expect(patch.reset, isFalse);
    expect(patch.removedMarkers, ['a']);
    expect(patch.removedLines, ['a']);
    expect(patch.markers.map((m) => m.id), ['b', 'c']);
    expect(patch.markers.first.position.latitude, 1);
    final codec = MapHost.pigeonChannelCodec;
    expect(codec.decodeMessage(codec.encodeMessage(patch)), patch);
  });

  test(
    'coalesces during initialization and while a patch is in flight',
    () async {
      final host = _Host()
        ..pauseInit = Completer<void>()
        ..pausePatch = Completer<void>();
      final controllers = <MapController>[];
      final session = MapSession(host, controllers.add, (e) => fail('$e'));
      final start = session.start(_camera, _scene('a'));
      session.update(_scene('b'));
      host.pauseInit!.complete();
      await pumpEventQueue();
      expect(host.patches.single.markers.single.id, 'b');
      expect(controllers, isEmpty);
      session.update(_scene('c'));
      session.update(_scene('d'));
      host.pausePatch!.complete();
      await start;
      expect(controllers, hasLength(1));
      expect(host.patches, hasLength(2));
      expect(host.patches.last.removedMarkers, ['b']);
      expect(host.patches.last.markers.single.id, 'd');
      session.dispose();
    },
  );

  test(
    'a failed patch invalidates the baseline and the next update repairs it',
    () async {
      final host = _Host();
      final errors = <MapException>[];
      final session = MapSession(host, (_) {}, errors.add);
      await session.start(_camera, _scene('a'));
      host.failure = PlatformException(code: 'provider');
      session.update(_scene('b'));
      await pumpEventQueue();
      expect(errors.single.code, MapErrorCode.platform);
      session.update(_scene('b'));
      await pumpEventQueue();
      expect(errors, hasLength(1));
      expect(host.patches, hasLength(2));
      host.failure = null;
      session.update(_scene('a'));
      await pumpEventQueue();
      expect(host.patches.last.reset, isTrue);
      expect(host.patches.last.markers.single.id, 'a');
      session.dispose();
    },
  );

  test('late initialization cannot revive a disposed view', () async {
    final host = _Host()..pauseInit = Completer<void>();
    final session = MapSession(
      host,
      (_) => fail('late onReady'),
      (e) => fail('$e'),
    );
    final start = session.start(_camera, _scene('a'));
    session.dispose();
    host.pauseInit!.complete();
    await start;
    expect(host.patches, isEmpty);
  });

  test('commands stay scoped and failures do not double-report', () async {
    final hosts = [_Host(), _Host()];
    final controllers = <MapController>[];
    final sessions = [
      for (final host in hosts)
        MapSession(host, controllers.add, (e) => fail('$e')),
    ];
    for (final session in sessions) {
      await session.start(_camera, _scene('a'));
    }
    await controllers.first.moveCamera(_camera);
    sessions.first.dispose();
    await expectLater(
      controllers.first.moveCamera(_camera),
      throwsA(
        isA<MapException>().having(
          (e) => e.code,
          'code',
          MapErrorCode.disposed,
        ),
      ),
    );
    await controllers.last.animateCamera(_camera);
    expect(hosts.first.animations, [false]);
    expect(hosts.last.animations, [true]);
    final bounds = GeoBounds(
      southWest: GeoPoint(0, 179),
      northEast: GeoPoint(1, -179),
    );
    await expectLater(
      controllers.last.fitBounds(bounds, padding: -1),
      throwsArgumentError,
    );
    await expectLater(
      controllers.last.fitBounds(bounds),
      throwsA(
        isA<MapException>().having(
          (e) => e.code,
          'code',
          MapErrorCode.invalidViewport,
        ),
      ),
    );
    sessions.last.dispose();
  });
}
