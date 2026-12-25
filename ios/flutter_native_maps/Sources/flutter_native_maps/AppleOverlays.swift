import MapKit

final class Pin: MKPointAnnotation {
  let id: String
  init(id: String) {
    self.id = id
    super.init()
  }
}

private final class Stroke: MKPolyline {
  var color: UIColor?
  var width: CGFloat = 0
}

final class AppleOverlays {
  private var markers = [String: Pin]()
  private var lines = [String: Stroke]()

  func apply(_ patch: WirePatch, to map: MKMapView) {
    if patch.reset {
      map.removeAnnotations(Array(markers.values))
      map.removeOverlays(Array(lines.values))
      markers.removeAll()
      lines.removeAll()
    }
    if let options = patch.options { configure(map, options) }
    for id in patch.removedMarkers {
      if let pin = markers.removeValue(forKey: id) { map.removeAnnotation(pin) }
    }
    for item in patch.markers {
      let pin = markers[item.id] ?? Pin(id: item.id)
      pin.coordinate = item.position.coordinate
      pin.title = item.title
      if markers.updateValue(pin, forKey: item.id) == nil { map.addAnnotation(pin) }
    }
    for id in patch.removedLines {
      if let line = lines.removeValue(forKey: id) { map.removeOverlay(line) }
    }
    for item in patch.lines {
      let points = item.points.map(\.coordinate)
      let line = Stroke(coordinates: points, count: points.count)
      func channel(_ shift: Int) -> CGFloat { CGFloat((item.argb >> shift) & 255) / 255 }
      line.color = UIColor(
        red: channel(16), green: channel(8), blue: channel(0), alpha: channel(24))
      line.width = item.width
      if let old = lines.updateValue(line, forKey: item.id) { map.removeOverlay(old) }
      map.addOverlay(line)
    }
  }

  func renderer(for overlay: MKOverlay) -> MKOverlayRenderer {
    guard let line = overlay as? Stroke else { return MKOverlayRenderer(overlay: overlay) }
    let renderer = MKPolylineRenderer(polyline: line)
    renderer.strokeColor = line.color
    renderer.lineWidth = line.width
    return renderer
  }

  private func configure(_ map: MKMapView, _ options: WireOptions) {
    switch options.appearance {
    case .system: map.overrideUserInterfaceStyle = .unspecified
    case .light: map.overrideUserInterfaceStyle = .light
    case .dark: map.overrideUserInterfaceStyle = .dark
    }
    if #available(iOS 16.0, *) {
      switch options.layer {
      case .standard: map.preferredConfiguration = MKStandardMapConfiguration()
      case .satellite: map.preferredConfiguration = MKImageryMapConfiguration()
      case .hybrid: map.preferredConfiguration = MKHybridMapConfiguration()
      }
    } else {
      switch options.layer {
      case .standard: map.mapType = .standard
      case .satellite: map.mapType = .satellite
      case .hybrid: map.mapType = .hybrid
      }
    }
  }
}
