import MapKit

extension WirePoint {
  var coordinate: CLLocationCoordinate2D { .init(latitude: latitude, longitude: longitude) }
  init(_ point: CLLocationCoordinate2D) {
    self.init(latitude: point.latitude, longitude: point.longitude)
  }
}

final class AppleMap: NSObject, MapHost, MKMapViewDelegate, UIGestureRecognizerDelegate {
  let map: MKMapView
  private let events: MapEvents
  private let overlays = AppleOverlays()
  private var reason = WireReason.unknown
  private var disposed = false

  init(frame: CGRect, events: MapEvents) {
    map = MKMapView(frame: frame)
    self.events = events
    super.init()
    let tap = UITapGestureRecognizer(target: self, action: #selector(tapped(_:)))
    let hold = UILongPressGestureRecognizer(target: self, action: #selector(held(_:)))
    tap.require(toFail: hold)
    for gesture in [tap, hold] {
      gesture.cancelsTouchesInView = false
      gesture.delegate = self
      map.addGestureRecognizer(gesture)
    }
  }

  func dispose() {
    disposed = true
    map.delegate = nil
  }

  @MainActor func initialize(camera: WireCamera) async throws {
    // UIKit may create the platform view before Flutter supplies its size.
    for _ in 0..<120 where map.bounds.isEmpty && !disposed {
      try await Task.sleep(nanoseconds: 16_000_000)
    }
    guard !disposed else {
      throw PigeonError(code: "disposed", message: "View was disposed", details: nil)
    }
    map.delegate = self
    try move(camera: camera, animated: false)
  }

  func apply(patch: WirePatch) throws { overlays.apply(patch, to: map) }

  private func validateViewport(_ padding: Double) throws {
    guard min(map.bounds.width, map.bounds.height) > 2 * padding else {
      throw PigeonError(code: "invalidViewport", message: "Map has no visible area", details: nil)
    }
  }

  func move(camera: WireCamera, animated: Bool) throws {
    try validateViewport(0)
    let scale = MKMapRect.world.width / (256 * pow(2, camera.zoom))
    let center = MKMapPoint(camera.center.coordinate)
    let width = map.bounds.width * scale
    let height = map.bounds.height * scale
    reason = .programmatic
    map.setVisibleMapRect(
      MKMapRect(
        x: center.x - width / 2, y: center.y - height / 2,
        width: width, height: height), animated: animated)
  }

  func fit(southWest: WirePoint, northEast: WirePoint, padding: Double, animated: Bool) throws {
    try validateViewport(padding)
    reason = .programmatic
    if southWest == northEast {
      map.setCenter(southWest.coordinate, animated: animated)
      return
    }
    let rect = Self.bounds(southWest: southWest, northEast: northEast)
    let inset = UIEdgeInsets(top: padding, left: padding, bottom: padding, right: padding)
    map.setVisibleMapRect(rect, edgePadding: inset, animated: animated)
  }

  static func bounds(southWest: WirePoint, northEast: WirePoint) -> MKMapRect {
    let sw = MKMapPoint(southWest.coordinate)
    let ne = MKMapPoint(northEast.coordinate)
    let width = ne.x - sw.x + (sw.x > ne.x ? MKMapRect.world.width : 0)
    return MKMapRect(x: sw.x, y: ne.y, width: max(1, width), height: max(1, sw.y - ne.y))
  }

  private func emit(_ send: @escaping @MainActor (MapEvents) async throws -> Void) {
    Task { @MainActor [weak self] in
      guard let self, !self.disposed else { return }
      do { try await send(self.events) } catch {
        if !self.disposed {
          NSLog("Flutter Native Maps: event delivery failed (%@)", String(describing: type(of: error)))
        }
      }
    }
  }

  func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch)
    -> Bool
  {
    var view = touch.view
    while let current = view {
      if current is MKAnnotationView || current is UIControl { return false }
      view = current.superview
    }
    return true
  }

  func gestureRecognizer(
    _ gestureRecognizer: UIGestureRecognizer,
    shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
  ) -> Bool { true }

  @objc private func tapped(_ gesture: UITapGestureRecognizer) {
    let point = WirePoint(map.convert(gesture.location(in: map), toCoordinateFrom: map))
    emit { try await $0.tapped(point: point) }
  }

  @objc private func held(_ gesture: UILongPressGestureRecognizer) {
    guard gesture.state == .began else { return }
    let point = WirePoint(map.convert(gesture.location(in: map), toCoordinateFrom: map))
    emit { try await $0.held(point: point) }
  }

  func mapView(_ mapView: MKMapView, didSelect view: MKAnnotationView) {
    guard let marker = view.annotation as? Pin else { return }
    mapView.deselectAnnotation(marker, animated: false)
    emit { try await $0.markerTapped(id: marker.id) }
  }

  func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
    overlays.renderer(for: overlay)
  }

  func mapView(_ mapView: MKMapView, regionWillChangeAnimated animated: Bool) {
    // No public MapKit change-reason API. Only claim a gesture with positive evidence.
    let gestures =
      (mapView.gestureRecognizers ?? []) + mapView.subviews.flatMap { $0.gestureRecognizers ?? [] }
    if gestures.contains(where: { $0.state == .began || $0.state == .changed }) {
      reason = .gesture
    }
  }

  func mapView(_ mapView: MKMapView, regionDidChangeAnimated animated: Bool) {
    let point = WirePoint(mapView.centerCoordinate)
    let source = reason
    reason = .unknown
    emit { try await $0.idle(center: point, reason: source) }
  }

  func mapViewDidFailLoadingMap(_ mapView: MKMapView, withError error: Error) {
    emit { try await $0.failed(message: error.localizedDescription) }
  }
}
