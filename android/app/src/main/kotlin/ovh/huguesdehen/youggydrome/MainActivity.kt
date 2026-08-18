package ovh.huguesdehen.youggydrome

import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

/**
 * AudioServiceActivity (not FlutterActivity): required by audio_service so the
 * media notification and lock screen take control of the app. It also hosts the
 * Google Cast bridge (method + event channels).
 */
class MainActivity : AudioServiceActivity() {
    private var castPlugin: YouggyCastPlugin? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val plugin = YouggyCastPlugin(applicationContext)
        castPlugin = plugin
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, YouggyCastPlugin.METHOD_CHANNEL)
            .setMethodCallHandler(plugin)
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, YouggyCastPlugin.EVENT_CHANNEL)
            .setStreamHandler(plugin)
    }

    override fun onDestroy() {
        castPlugin?.dispose()
        castPlugin = null
        super.onDestroy()
    }
}