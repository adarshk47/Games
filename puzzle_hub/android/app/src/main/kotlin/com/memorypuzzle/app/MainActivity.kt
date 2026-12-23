package com.memorypuzzle.app

import android.content.Context
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.os.Bundle
import androidx.activity.enableEdgeToEdge
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        // Android 15+: draw behind the status / navigation bars with the
        // non-deprecated API (the Flutter UI keeps its SafeArea padding).
        enableEdgeToEdge()
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "masterg/nearby").setMethodCallHandler { call, result ->
            if (call.method == "useWifi") {
                useWifi(call.arguments == true)
                result.success(null)
            } else {
                result.notImplemented()
            }
        }
    }

    /**
     * Nearby games: a hotspot without mobile data has no internet, so Android
     * would send our connections over mobile data. While a nearby room is
     * open the app uses the Wi-Fi network.
     */
    @Suppress("DEPRECATION")
    private fun useWifi(on: Boolean) {
        try {
            val cm = getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
            val wifi = if (!on) null else cm.allNetworks.firstOrNull {
                cm.getNetworkCapabilities(it)?.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) == true
            }
            cm.bindProcessToNetwork(wifi)
        } catch (e: Exception) {
            // Without it the player can still turn mobile data off.
        }
    }
}
