package com.meeso.anaboliq

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Registers the workout-timer method channel so Dart can drive the
        // foreground service and receive `timerFinished` events (ADR-0003).
        WorkoutTimerService.ChannelBridge.register(
            flutterEngine.dartExecutor.binaryMessenger,
            applicationContext,
        )
    }
}
