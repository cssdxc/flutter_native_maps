package dev.flutternativemaps

import com.google.android.gms.maps.GoogleMap
import com.google.android.gms.maps.model.MapColorScheme
import com.google.android.gms.maps.model.Marker
import com.google.android.gms.maps.model.MarkerOptions
import com.google.android.gms.maps.model.Polyline
import com.google.android.gms.maps.model.PolylineOptions

internal class GoogleOverlays(private val map: GoogleMap, private val density: Float) {
    private val markers = mutableMapOf<String, Marker>()
    private val lines = mutableMapOf<String, Polyline>()

    fun applyPatch(patch: WirePatch) {
        if (patch.reset) {
            markers.values.forEach { it.remove() }
            lines.values.forEach { it.remove() }
            markers.clear()
            lines.clear()
        }
        patch.options?.let { options ->
            map.mapType = when (options.layer) {
                WireLayer.STANDARD -> GoogleMap.MAP_TYPE_NORMAL
                WireLayer.SATELLITE -> GoogleMap.MAP_TYPE_SATELLITE
                WireLayer.HYBRID -> GoogleMap.MAP_TYPE_HYBRID
            }
            map.mapColorScheme = when (options.appearance) {
                WireAppearance.SYSTEM -> MapColorScheme.FOLLOW_SYSTEM
                WireAppearance.LIGHT -> MapColorScheme.LIGHT
                WireAppearance.DARK -> MapColorScheme.DARK
            }
        }
        patch.removedMarkers.forEach { markers.remove(it)?.remove() }
        patch.removedLines.forEach { lines.remove(it)?.remove() }
        for (item in patch.markers) {
            val marker = markers.getOrPut(item.id) {
                checkNotNull(map.addMarker(MarkerOptions().position(item.position.latLng())))
            }
            marker.tag = item.id
            marker.position = item.position.latLng()
            marker.title = item.title
        }
        for (item in patch.lines) {
            val line = lines.getOrPut(item.id) { map.addPolyline(PolylineOptions()) }
            line.points = item.points.map { it.latLng() }
            line.width = item.width.toFloat() * density
            line.color = item.argb.toInt()
        }
    }
}
