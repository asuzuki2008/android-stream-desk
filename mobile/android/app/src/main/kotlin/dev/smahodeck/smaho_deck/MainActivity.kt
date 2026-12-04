package dev.smahodeck.smaho_deck

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.BatteryManager
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: io.flutter.embedding.engine.FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val store = android.util.AtomicFile(java.io.File(noBackupFilesDir, "paired-hosts.json"))
        io.flutter.plugin.common.MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "smaho_deck/paired_hosts")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "read" -> result.success(if (store.baseFile.exists()) store.readFully().toString(Charsets.UTF_8) else null)
                        "write" -> {
                            val stream = store.startWrite()
                            try {
                                stream.write((call.arguments as String).toByteArray(Charsets.UTF_8))
                                store.finishWrite(stream)
                            } catch (e: Exception) {
                                store.failWrite(stream)
                                throw e
                            }
                            result.success(null)
                        }
                        else -> result.notImplemented()
                    }
                } catch (e: java.io.IOException) {
                    result.error("storage", "PCの接続情報を読み書きできませんでした", null)
                }
            }
    }

    private val powerReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            updateScreenTimeout(intent)
        }
    }

    private fun updateScreenTimeout(battery: Intent?) {
        val pluggedIn = (battery?.getIntExtra(BatteryManager.EXTRA_PLUGGED, 0) ?: 0) != 0
        if (pluggedIn) {
            window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        } else {
            window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        }
    }

    override fun onStart() {
        super.onStart()
        val battery = registerReceiver(powerReceiver, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
        updateScreenTimeout(battery)
    }

    override fun onStop() {
        unregisterReceiver(powerReceiver)
        updateScreenTimeout(null)
        super.onStop()
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus) {
            WindowCompat.getInsetsController(window, window.decorView).apply {
                systemBarsBehavior = WindowInsetsControllerCompat.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
                hide(WindowInsetsCompat.Type.systemBars())
            }
        }
    }
}
