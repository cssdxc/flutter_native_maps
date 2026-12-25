import MapKit
import Testing

@testable import flutter_native_maps

struct RunnerTests {
  @Test func fitsAcrossDateLine() {
    let rect = AppleMap.bounds(
      southWest: WirePoint(latitude: -1, longitude: 179),
      northEast: WirePoint(latitude: 1, longitude: -179))
    #expect(rect.width < MKMapRect.world.width / 100)
    #expect(rect.maxX > MKMapRect.world.maxX)
  }
}
