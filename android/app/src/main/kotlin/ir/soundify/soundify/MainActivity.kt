package ir.soundify.soundify

import android.Manifest
import android.content.pm.PackageManager
import android.database.ContentObserver
import android.media.AudioManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import com.ryanheise.audioservice.AudioServiceFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import kotlin.math.roundToInt

// AudioServiceFragmentActivity:
//  - is a FragmentActivity  -> required by local_auth (biometric prompt)
//  - wires audio_service    -> required by just_audio_background (notification / lock screen)
class MainActivity : AudioServiceFragmentActivity() {

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // Android 13+ needs the POST_NOTIFICATIONS runtime permission to show
        // the media notification. A tiny channel instead of a whole plugin:
        //   isGranted → Boolean, request → Boolean (result of the dialog).
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isGranted" -> result.success(isNotificationPermissionGranted())
                    "request" -> requestNotificationPermission(result)
                    else -> result.notImplemented()
                }
            }

        // Media volume (the one the hardware buttons change), as 0.0–1.0:
        //   set(Double) → Double (the level actually applied, rounded to the
        //   phone's volume steps). The current level comes from the events.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, VOLUME_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "set" -> {
                        val fraction = (call.arguments as? Number)?.toDouble()
                        if (fraction == null) {
                            result.error("bad_args", "set expects a number", null)
                        } else {
                            setMediaVolume(fraction)
                            result.success(mediaVolume())
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        // Every volume change (hardware buttons, system panel, this app),
        // so the slider follows. Volume changes are written to system
        // settings, which a ContentObserver can watch.
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, VOLUME_EVENTS)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                    stopVolumeObserver()
                    val observer = object : ContentObserver(Handler(Looper.getMainLooper())) {
                        override fun onChange(selfChange: Boolean) {
                            events.success(mediaVolume())
                        }
                    }
                    contentResolver.registerContentObserver(
                        Settings.System.CONTENT_URI,
                        true,
                        observer,
                    )
                    volumeObserver = observer
                    events.success(mediaVolume()) // current level right away
                }

                override fun onCancel(arguments: Any?) = stopVolumeObserver()
            })
    }

    override fun onDestroy() {
        stopVolumeObserver()
        super.onDestroy()
    }

    private val audioManager by lazy { getSystemService(AUDIO_SERVICE) as AudioManager }
    private var volumeObserver: ContentObserver? = null

    private fun mediaVolume(): Double {
        val max = audioManager.getStreamMaxVolume(AudioManager.STREAM_MUSIC)
        if (max <= 0) return 0.0
        return audioManager.getStreamVolume(AudioManager.STREAM_MUSIC).toDouble() / max
    }

    private fun setMediaVolume(fraction: Double) {
        val max = audioManager.getStreamMaxVolume(AudioManager.STREAM_MUSIC)
        val index = (fraction.coerceIn(0.0, 1.0) * max).roundToInt()
        // Flags 0: no system volume panel on top of our own slider.
        audioManager.setStreamVolume(AudioManager.STREAM_MUSIC, index, 0)
    }

    private fun stopVolumeObserver() {
        volumeObserver?.let { contentResolver.unregisterContentObserver(it) }
        volumeObserver = null
    }

    private var pendingResult: MethodChannel.Result? = null

    private fun isNotificationPermissionGranted(): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
            ContextCompat.checkSelfPermission(
                this,
                Manifest.permission.POST_NOTIFICATIONS,
            ) == PackageManager.PERMISSION_GRANTED

    private fun requestNotificationPermission(result: MethodChannel.Result) {
        if (isNotificationPermissionGranted()) {
            result.success(true)
            return
        }
        // Only one request at a time.
        pendingResult?.success(false)
        pendingResult = result
        ActivityCompat.requestPermissions(
            this,
            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
            REQUEST_CODE,
        )
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQUEST_CODE) {
            pendingResult?.success(
                grantResults.isNotEmpty() &&
                    grantResults[0] == PackageManager.PERMISSION_GRANTED,
            )
            pendingResult = null
        }
    }

    private companion object {
        const val CHANNEL = "ir.soundify.soundify/notifications"
        const val VOLUME_CHANNEL = "ir.soundify.soundify/volume"
        const val VOLUME_EVENTS = "ir.soundify.soundify/volume/changes"
        const val REQUEST_CODE = 4201
    }
}
