# Flutter Native Maps example

See [setup](../README.md#setup). Run `flutter run` from this directory on iOS or
Android. Android needs `MAPS_API_KEY` in the build environment. No location
permission or backend is needed. The waterfront line is sample geometry, not directions.

Tap a marker, long press to reposition a pin, toggle the appearance, then fit the route.
Run `flutter test integration_test/plugin_integration_test.dart -d <device-id>`
for a separate two-view lifecycle check. Use a configured Android device or iOS simulator.
