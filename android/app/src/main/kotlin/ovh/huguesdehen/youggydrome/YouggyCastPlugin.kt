package ovh.huguesdehen.youggydrome

import android.content.Context
import android.net.Uri
import android.os.Handler
import android.os.Looper
import androidx.mediarouter.media.MediaRouteSelector
import androidx.mediarouter.media.MediaRouter
import com.google.android.gms.cast.Cast
import com.google.android.gms.cast.CastMediaControlIntent
import com.google.android.gms.cast.MediaInfo
import com.google.android.gms.cast.MediaMetadata
import com.google.android.gms.cast.MediaQueueItem
import com.google.android.gms.cast.MediaSeekOptions
import com.google.android.gms.cast.MediaStatus
import com.google.android.gms.cast.framework.CastContext
import com.google.android.gms.cast.framework.CastSession
import com.google.android.gms.cast.framework.CastState
import com.google.android.gms.cast.framework.CastStateListener
import com.google.android.gms.cast.framework.SessionManagerListener
import com.google.android.gms.cast.framework.media.RemoteMediaClient
import com.google.android.gms.common.ConnectionResult
import com.google.android.gms.common.GoogleApiAvailability
import com.google.android.gms.common.images.WebImage
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject

/**
 * Bridge between Flutter and the Google Cast SDK.
 *
 * Discovery is exposed through androidx MediaRouter so the device picker is
 * rendered by Flutter (no AppCompat dialog). Session and playback go through the
 * Cast framework SessionManager / RemoteMediaClient. All Cast calls run on the
 * main thread; events are pushed back through a single EventChannel with a
 * "type" discriminator.
 */
class YouggyCastPlugin(private val appContext: Context) :
    MethodChannel.MethodCallHandler, EventChannel.StreamHandler {

    companion object {
        const val METHOD_CHANNEL = "youggydrome/cast"
        const val EVENT_CHANNEL = "youggydrome/cast/events"
        private const val RECEIVER_APP_ID = "CC1AD845" // default media receiver
    }

    private val main = Handler(Looper.getMainLooper())
    private var sink: EventChannel.EventSink? = null

    private var castContext: CastContext? = null
    private var mediaRouter: MediaRouter? = null
    private var routeSelector: MediaRouteSelector? = null
    private var scanning = false

    private var remoteMediaClient: RemoteMediaClient? = null
    private var attachedSession: CastSession? = null
    private var lastPositionMs: Long = 0
    private var lastContentId: String? = null

    // ------------------------------------------------------------- lifecycle

    fun dispose() {
        stopScan()
        detachRemoteClient()
        castContext?.sessionManager?.removeSessionManagerListener(sessionListener, CastSession::class.java)
        castContext?.removeCastStateListener(castStateListener)
    }

    private fun ensureContext(): CastContext? {
        castContext?.let { return it }
        val availability = GoogleApiAvailability.getInstance().isGooglePlayServicesAvailable(appContext)
        if (availability != ConnectionResult.SUCCESS) return null
        return try {
            val ctx = CastContext.getSharedInstance(appContext)
            castContext = ctx
            routeSelector = MediaRouteSelector.Builder()
                .addControlCategory(CastMediaControlIntent.categoryForCast(RECEIVER_APP_ID))
                .build()
            mediaRouter = MediaRouter.getInstance(appContext)
            ctx.addCastStateListener(castStateListener)
            ctx.sessionManager.addSessionManagerListener(sessionListener, CastSession::class.java)
            ctx.sessionManager.currentCastSession?.let { attachSession(it) }
            ctx
        } catch (e: Exception) {
            null
        }
    }

    // ---------------------------------------------------------- method calls

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "initialize" -> result.success(ensureContext() != null)
            "startDiscovery" -> { startScan(); result.success(null) }
            "stopDiscovery" -> { stopScan(); result.success(null) }
            "getState" -> result.success(currentStateMap())
            "selectRoute" -> { selectRoute(call.argument<String>("routeId")); result.success(null) }
            "endSession" -> { endSession(); result.success(null) }
            "loadQueue" -> { loadQueue(call); result.success(null) }
            "play" -> { main.post { remoteMediaClient?.play() }; result.success(null) }
            "pause" -> { main.post { remoteMediaClient?.pause() }; result.success(null) }
            "seek" -> {
                val ms = (call.argument<Number>("positionMs") ?: 0).toLong()
                main.post { remoteMediaClient?.seek(MediaSeekOptions.Builder().setPosition(ms).build()) }
                result.success(null)
            }
            "next" -> { main.post { remoteMediaClient?.queueNext(null) }; result.success(null) }
            "previous" -> { main.post { remoteMediaClient?.queuePrev(null) }; result.success(null) }
            "setVolume" -> {
                val v = (call.argument<Number>("volume") ?: 1.0).toDouble()
                main.post {
                    try {
                        attachedSession?.volume = v.coerceIn(0.0, 1.0)
                    } catch (_: Exception) {}
                }
                result.success(null)
            }
            "stop" -> { main.post { remoteMediaClient?.stop() }; result.success(null) }
            else -> result.notImplemented()
        }
    }

    // ------------------------------------------------------------- discovery

    private val routerCallback = object : MediaRouter.Callback() {
        override fun onRouteAdded(router: MediaRouter, route: MediaRouter.RouteInfo) = emitRoutes()
        override fun onRouteRemoved(router: MediaRouter, route: MediaRouter.RouteInfo) = emitRoutes()
        override fun onRouteChanged(router: MediaRouter, route: MediaRouter.RouteInfo) = emitRoutes()
    }

    private fun startScan() {
        val selector = ensureContext()?.let { routeSelector } ?: return
        main.post {
            if (!scanning) {
                mediaRouter?.addCallback(selector, routerCallback, MediaRouter.CALLBACK_FLAG_PERFORM_ACTIVE_SCAN)
                scanning = true
            }
            emitRoutes()
        }
    }

    private fun stopScan() {
        if (!scanning) return
        main.post {
            mediaRouter?.removeCallback(routerCallback)
            scanning = false
        }
    }

    private fun emitRoutes() {
        val selector = routeSelector ?: return
        val router = mediaRouter ?: return
        val list = router.routes
            .filter { it.matchesSelector(selector) }
            .map { r ->
                mapOf(
                    "id" to r.id,
                    "name" to r.name,
                    "description" to (r.description ?: ""),
                    "isSelected" to r.isSelected,
                    "connectionState" to r.connectionState
                )
            }
        send(mapOf("type" to "routes", "routes" to list))
    }

    private fun selectRoute(routeId: String?) {
        if (routeId == null) return
        ensureContext()
        main.post {
            mediaRouter?.routes?.firstOrNull { it.id == routeId }?.select()
        }
    }

    private fun endSession() {
        ensureContext()
        main.post { castContext?.sessionManager?.endCurrentSession(true) }
    }

    // --------------------------------------------------------------- session

    private val sessionListener = object : SessionManagerListener<CastSession> {
        override fun onSessionStarted(session: CastSession, sessionId: String) = attachSession(session)
        override fun onSessionResumed(session: CastSession, wasSuspended: Boolean) = attachSession(session)
        override fun onSessionStarting(session: CastSession) {}
        override fun onSessionStartFailed(session: CastSession, error: Int) =
            send(mapOf("type" to "error", "message" to "start_failed:$error"))
        override fun onSessionEnding(session: CastSession) = captureRemote()
        override fun onSessionEnded(session: CastSession, error: Int) {
            detachRemoteClient()
            send(disconnectMap())
        }
        override fun onSessionResuming(session: CastSession, sessionId: String) {}
        override fun onSessionResumeFailed(session: CastSession, error: Int) {}
        override fun onSessionSuspended(session: CastSession, reason: Int) = captureRemote()
    }

    private fun attachSession(session: CastSession) {
        val client = session.remoteMediaClient ?: return
        detachRemoteClient()
        attachedSession = session
        session.addCastListener(volumeListener)
        remoteMediaClient = client
        client.registerCallback(remoteCallback)
        client.addProgressListener(progressListener, 500)
        val device = session.castDevice?.friendlyName ?: "Chromecast"
        send(mapOf("type" to "connected", "deviceName" to device, "volume" to session.volume))
        emitMediaStatus()
    }

    private fun detachRemoteClient() {
        attachedSession?.removeCastListener(volumeListener)
        attachedSession = null
        remoteMediaClient?.let {
            it.unregisterCallback(remoteCallback)
            it.removeProgressListener(progressListener)
        }
        remoteMediaClient = null
    }

    private val volumeListener = object : Cast.Listener() {
        override fun onVolumeChanged() = emitVolume()
    }

    private fun emitVolume() {
        val session = attachedSession ?: return
        send(mapOf("type" to "volume", "volume" to session.volume))
    }

    private val progressListener = RemoteMediaClient.ProgressListener { progressMs, durationMs ->
        if (progressMs > 0) lastPositionMs = progressMs
        send(mapOf("type" to "progress", "positionMs" to progressMs, "durationMs" to durationMs))
    }

    private val remoteCallback = object : RemoteMediaClient.Callback() {
        override fun onStatusUpdated() = emitMediaStatus()
        override fun onMetadataUpdated() = emitMediaStatus()
        override fun onQueueStatusUpdated() = emitMediaStatus()
    }

    private fun captureRemote() {
        val client = remoteMediaClient ?: return
        lastPositionMs = client.approximateStreamPosition
        lastContentId = currentContentId(client) ?: lastContentId
    }

    private fun currentContentId(client: RemoteMediaClient): String? {
        val custom = client.currentItem?.media?.customData ?: client.mediaInfo?.customData
        val songId = custom?.optString("songId")
        return if (songId.isNullOrEmpty()) null else songId
    }

    private fun emitMediaStatus() {
        val client = remoteMediaClient ?: return
        lastContentId = currentContentId(client) ?: lastContentId
        send(
            mapOf(
                "type" to "media",
                "playerState" to client.playerState,
                "isPlaying" to client.isPlaying,
                "positionMs" to client.approximateStreamPosition,
                "durationMs" to (client.mediaInfo?.streamDuration ?: 0L),
                "contentId" to (lastContentId ?: "")
            )
        )
    }

    private fun disconnectMap(): Map<String, Any?> = mapOf(
        "type" to "disconnected",
        "positionMs" to lastPositionMs,
        "contentId" to (lastContentId ?: "")
    )

    // --------------------------------------------------------------- loading

    private fun loadQueue(call: MethodCall) {
        val client = remoteMediaClient ?: return
        @Suppress("UNCHECKED_CAST")
        val items = call.argument<List<Map<String, Any?>>>("items") ?: return
        val startIndex = (call.argument<Number>("startIndex") ?: 0).toInt()
        val startAtMs = (call.argument<Number>("startAtMs") ?: 0).toLong()
        val queueItems = items.map { buildQueueItem(it) }.toTypedArray()
        if (queueItems.isEmpty()) return
        val safeIndex = startIndex.coerceIn(0, queueItems.size - 1)
        main.post {
            client.queueLoad(queueItems, safeIndex, MediaStatus.REPEAT_MODE_REPEAT_OFF, startAtMs, JSONObject())
        }
    }

    private fun buildQueueItem(map: Map<String, Any?>): MediaQueueItem {
        val url = map["url"] as? String ?: ""
        val contentType = map["contentType"] as? String ?: "audio/mpeg"
        val isLive = map["isLive"] as? Boolean ?: false
        val meta = MediaMetadata(MediaMetadata.MEDIA_TYPE_MUSIC_TRACK)
        (map["title"] as? String)?.let { meta.putString(MediaMetadata.KEY_TITLE, it) }
        (map["artist"] as? String)?.let { meta.putString(MediaMetadata.KEY_ARTIST, it) }
        (map["album"] as? String)?.let { meta.putString(MediaMetadata.KEY_ALBUM_TITLE, it) }
        (map["imageUrl"] as? String)?.let { if (it.isNotEmpty()) meta.addImage(WebImage(Uri.parse(it))) }
        val custom = JSONObject()
        (map["songId"] as? String)?.let { custom.put("songId", it) }
        val info = MediaInfo.Builder(url)
            .setStreamType(if (isLive) MediaInfo.STREAM_TYPE_LIVE else MediaInfo.STREAM_TYPE_BUFFERED)
            .setContentType(contentType)
            .setMetadata(meta)
            .setCustomData(custom)
            .build()
        return MediaQueueItem.Builder(info).setAutoplay(true).build()
    }

    // -------------------------------------------------------- state / events

    private val castStateListener = CastStateListener { state ->
        val available = state != CastState.NO_DEVICES_AVAILABLE
        send(mapOf("type" to "availability", "available" to available, "castState" to state))
    }

    private fun currentStateMap(): Map<String, Any?> {
        val ctx = ensureContext()
        val available = ctx != null && ctx.castState != CastState.NO_DEVICES_AVAILABLE
        val connected = ctx?.sessionManager?.currentCastSession?.isConnected == true
        return mapOf("available" to available, "connected" to connected)
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        sink = events
        ensureContext()?.let {
            send(mapOf("type" to "availability", "available" to (it.castState != CastState.NO_DEVICES_AVAILABLE)))
        }
    }

    override fun onCancel(arguments: Any?) {
        sink = null
    }

    private fun send(payload: Map<String, Any?>) {
        val s = sink ?: return
        main.post { s.success(payload) }
    }
}
