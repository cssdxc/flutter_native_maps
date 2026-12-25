package dev.flutternativemaps

import android.content.Context
import android.content.pm.PackageManager
import android.util.Log
import android.widget.FrameLayout
import androidx.lifecycle.DefaultLifecycleObserver
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleOwner
import com.google.android.gms.common.ConnectionResult
import com.google.android.gms.common.GoogleApiAvailabilityLight
import com.google.android.gms.maps.CameraUpdate
import com.google.android.gms.maps.CameraUpdateFactory
import com.google.android.gms.maps.GoogleMap
import com.google.android.gms.maps.MapView
import com.google.android.gms.maps.model.LatLng
import com.google.android.gms.maps.model.LatLngBounds
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.platform.PlatformView
import kotlin.math.roundToInt
import kotlinx.coroutines.*

internal fun WirePoint.latLng() = LatLng(latitude, longitude)
private fun LatLng.point() = WirePoint(latitude, longitude)

internal class GoogleMapView(
    private val context: Context,
    private val messenger: BinaryMessenger,
    private val suffix: String,
    private val lifecycle: Lifecycle?,
) : PlatformView, MapHost, DefaultLifecycleObserver {
    private val root = FrameLayout(context)
    private val density = context.resources.displayMetrics.density
    private val events = MapEvents(messenger, suffix)
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private val ready = CompletableDeferred<GoogleMap>()
    private var nativeView: MapView? = null
    private lateinit var map: GoogleMap
    private lateinit var overlays: GoogleOverlays
    private var reason = WireReason.UNKNOWN
    private var disposed = false

    init { MapHost.setUp(messenger, this, suffix) }

    override fun getView() = root

    @Suppress("DEPRECATION")
    override suspend fun initialize(camera: WireCamera) {
        if (disposed) throw FlutterError("disposed", "View was disposed")
        val owner = lifecycle ?: throw FlutterError("configuration", "No hosting Activity")
        val info = context.packageManager.getApplicationInfo(context.packageName, PackageManager.GET_META_DATA)
        if (info.metaData?.getString("com.google.android.geo.API_KEY").isNullOrBlank()) {
            throw FlutterError("configuration", "Set com.google.android.geo.API_KEY in the host manifest.")
        }
        val status = GoogleApiAvailabilityLight.getInstance().isGooglePlayServicesAvailable(context)
        if (status != ConnectionResult.SUCCESS) {
            throw FlutterError("serviceUnavailable", "Google Play services unavailable ($status)")
        }
        val view = MapView(context)
        nativeView = view
        root.addView(view, FrameLayout.LayoutParams(-1, -1))
        view.onCreate(null)
        owner.addObserver(this)
        view.getMapAsync { ready.complete(it) }
        map = withTimeoutOrNull(30000) { ready.await() }
            ?: throw FlutterError("serviceUnavailable", "Google Map initialization timed out")
        if (disposed) throw FlutterError("disposed", "View was disposed")
        overlays = GoogleOverlays(map, density)
        map.uiSettings.isMapToolbarEnabled = false
        map.setOnMapClickListener { emit { tapped(it.point()) } }
        map.setOnMapLongClickListener { emit { held(it.point()) } }
        map.setOnMarkerClickListener { marker ->
            val id = marker.tag as? String ?: return@setOnMarkerClickListener false
            emit { markerTapped(id) }
            true
        }
        map.setOnCameraMoveStartedListener { source ->
            reason = when (source) {
                GoogleMap.OnCameraMoveStartedListener.REASON_GESTURE -> WireReason.GESTURE
                GoogleMap.OnCameraMoveStartedListener.REASON_DEVELOPER_ANIMATION -> WireReason.PROGRAMMATIC
                else -> WireReason.UNKNOWN
            }
        }
        map.setOnCameraIdleListener {
            val center = map.cameraPosition.target.point()
            val source = reason
            reason = WireReason.UNKNOWN
            emit { idle(center, source) }
        }
        move(camera, false)
    }

    private fun emit(send: suspend MapEvents.() -> Unit) {
        scope.launch {
            try { events.send() } catch (error: FlutterError) {
                if (!disposed) Log.e("FlutterNativeMaps", "Event delivery failed: ${error.code}")
            }
        }
    }

    override fun apply(patch: WirePatch) = overlays.applyPatch(patch)

    private fun update(camera: CameraUpdate, animated: Boolean) {
        if (animated) map.animateCamera(camera) else map.moveCamera(camera)
    }

    override fun move(camera: WireCamera, animated: Boolean) = update(
        CameraUpdateFactory.newLatLngZoom(camera.center.latLng(), camera.zoom.toFloat()), animated)

    override fun fit(southWest: WirePoint, northEast: WirePoint, padding: Double, animated: Boolean) {
        val inset = (padding * density).roundToInt()
        if (minOf(root.width, root.height) <= 2L * inset) {
            throw FlutterError("invalidViewport", "Padding leaves no visible area")
        }
        val bounds = LatLngBounds(southWest.latLng(), northEast.latLng())
        val camera = if (bounds.southwest == bounds.northeast) {
            CameraUpdateFactory.newLatLng(bounds.southwest)
        } else {
            CameraUpdateFactory.newLatLngBounds(bounds, root.width, root.height, inset)
        }
        update(camera, animated)
    }

    override fun onStart(owner: LifecycleOwner) { nativeView?.onStart() }
    override fun onResume(owner: LifecycleOwner) { nativeView?.onResume() }
    override fun onPause(owner: LifecycleOwner) { nativeView?.onPause() }
    override fun onStop(owner: LifecycleOwner) { nativeView?.onStop() }
    override fun onDestroy(owner: LifecycleOwner) = dispose()

    override fun dispose() {
        if (disposed) return
        disposed = true
        MapHost.setUp(messenger, null, suffix)
        scope.cancel()
        ready.completeExceptionally(FlutterError("disposed", "View was disposed"))
        lifecycle?.removeObserver(this)
        if (::map.isInitialized) {
            map.setOnMapClickListener(null)
            map.setOnMapLongClickListener(null)
            map.setOnMarkerClickListener(null)
            map.setOnCameraIdleListener(null)
            map.setOnCameraMoveStartedListener(null)
        }
        nativeView?.let { view ->
            val state = lifecycle?.currentState
            if (state == Lifecycle.State.RESUMED) view.onPause()
            if (state?.isAtLeast(Lifecycle.State.STARTED) == true) view.onStop()
            view.onDestroy()
        }
        nativeView = null
        root.removeAllViews()
    }
}
