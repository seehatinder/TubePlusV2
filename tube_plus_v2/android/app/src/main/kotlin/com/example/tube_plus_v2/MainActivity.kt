package com.example.tube_plus_v2

import android.net.TrafficStats
import android.os.Process
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.tubepulse/traffic_stats"
        ).setMethodCallHandler { call, result ->
            if (call.method == "getUidTraffic") {
                val uid = Process.myUid()
                val rx = TrafficStats.getUidRxBytes(uid)
                val tx = TrafficStats.getUidTxBytes(uid)
                if (rx == TrafficStats.UNSUPPORTED.toLong() || tx == TrafficStats.UNSUPPORTED.toLong()) {
                    result.success(null)
                } else {
                    result.success(mapOf("rxBytes" to rx, "txBytes" to tx))
                }
            } else {
                result.notImplemented()
            }
        }
    }
}
