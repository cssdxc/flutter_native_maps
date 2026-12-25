# Flutter Native Maps

One Flutter widget, two native map engines. **Developer preview** for iOS 15+ (Apple MapKit) and Android API 24+ (Google Maps SDK). Not a navigation, place search, or location-tracking library.

[Architecture](docs/architecture.md) · [Example](example/lib/main.dart) · [Release checklist](docs/release.md)

## Setup

Use Flutter 3.50.4 / Dart 3.14.4 or newer. Add the Git dependency to your app’s `pubspec.yaml`. Pin `ref` to a verified commit for reproducible builds.

```yaml
dependencies:
  flutter_native_maps:
    git:
      url: https://github.com/cssdxc/flutter_native_maps.git
      ref: main
```

For local development, put the plugin next to your app and use a path instead:

```yaml
dependencies:
  flutter_native_maps:
    path: ../flutter_native_maps
```

**iOS** — Set the deployment target to at least 15.0. MapKit is a system framework. No Google key or location permission is required. Keep Apple's attribution visible.

**Android** — Use a Google Play services device. Enable Maps SDK for Android in a billing-enabled Google Cloud project. Restrict a client key to that SDK and your application ID + signing certificate SHA-1. The host supplies the key, not the plugin. Put this inside the host manifest's `<application>`:

```xml
<meta-data android:name="com.google.android.geo.API_KEY" android:value="${mapsApiKey}" />
```

In `android/app/build.gradle.kts` inside `android.defaultConfig`:

```kotlin
manifestPlaceholders["mapsApiKey"] = providers.environmentVariable("MAPS_API_KEY").orElse("").get()
```

Set `MAPS_API_KEY` in the build environment, then rebuild. Never commit a key. Injection keeps keys out of source control, **not** out of the distributed app. The example is preconfigured for `dev.flutternativemaps.example`. Without a key the Android example reports a configuration error. A revoked or wrongly restricted key may still produce a blank basemap: check native SDK diagnostics. Do not combine this dependency with the Google Navigation SDK.

## Use

```dart
import 'package:flutter_native_maps/flutter_native_maps.dart';

final pier = GeoPoint(37.8087, -122.4098);
final map = NativeMap(
  initialCamera: MapCamera(center: pier, zoom: 13),
  options: const MapOptions(appearance: MapAppearance.dark),
  markers: [MapMarker(id: MarkerId('pier'), position: pier)],
  onMarkerTap: (id) => print(id.value),
  onError: (error) => print(error.code),
);
```

Give the widget bounded, nonzero space. Keep its key stable across rebuilds. Change `markers`, `polylines` or `options` to update the scene. Capture the `MapController` in `onReady` for `moveCamera`, `animateCamera` and `fitBounds`. Commands throw `MapException` on platform failure. Do not call commands from `build`.

| Contract | Meaning |
| --- | --- |
| Coordinates | WGS-84, latitude first. `west > east` crosses the antimeridian. |
| Camera | Zoom 0–22, 256 logical pixels per world at zoom 0. Native limits and projection can change the visible area. Prefer `fitBounds` for route previews. |
| Style | Standard, satellite, hybrid; system/light/dark is a preference for supported map content, not a filter on aerial imagery. |
| Overlays | Stable IDs unique within each kind. Native pins and solid polylines. Width and uniform bounds padding are logical pixels. |
| Events | Tap, long press, marker tap, idle center and change reason. `unknown` is valid; MapKit gesture classification is best effort. |
| Lifetime | `onReady` means initialized and first scene applied, **not** tiles loaded. Recreate with a new key to retry a failed initialization or an unchanged failed scene. Old controllers become invalid. |

## Run locally

```sh
flutter pub get
flutter analyze
flutter test
cd example
flutter test
flutter run
```

The [device test](example/integration_test/plugin_integration_test.dart) exercises two map instances, overlay installation, camera calls and teardown. It needs a configured device; ordinary unit tests do not.

## License

[MIT](LICENSE). This license covers the plugin code, not third-party SDKs, map data, or services. Review the applicable Apple and Google terms for your app.
