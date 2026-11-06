package com.meeso.anaboliq

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.atomic.AtomicReference

/**
 * The native workout-timer foreground service (ADR-0003, TASK-0002).
 *
 * Responsibilities, driven from Dart over the fixed platform channel
 * `com.meeso.anaboliq/workout_timer`:
 *
 * - `startSession {sessionId}` — starts this service as a foreground service
 *   and shows the persistent "Workout in progress" notification.
 * - `showTimer {label, endTimeMillis}` — arms the countdown; the ongoing
 *   notification is updated once a second to "<label> — mm:ss remaining"
 *   via a Handler loop. At zero the service plays a bundled beep
 *   (`res/raw/timer_end_beep.wav`) via MediaPlayer on the default
 *   notification stream, posts a normal-importance "Time's up"
 *   notification (tap opens MainActivity) and calls back `timerFinished
 *   {label}` to Dart — an alert only, never the source of truth.
 * - `clearTimer {}` — disarms the countdown; the notification returns to
 *   the generic text.
 * - `stopSession {}` — stops the service and removes the notification.
 *
 * Design constraints (ADR-0003): NO AlarmManager, no wake lock, no alarm
 * stream, no broadcast receivers. The Dart side always recomputes remaining
 * time from the persisted timer timestamps on the performed set; this
 * service's countdown and end signal are a convenience for backgrounded /
 * locked-screen usage.
 */
class WorkoutTimerService : Service() {

    private val handler = Handler(Looper.getMainLooper())
    private var beepPlayer: MediaPlayer? = null

    /** The armed countdown's display label; `null` while no timer is armed. */
    private var armedLabel: String? = null

    /** Wall-clock epoch millis when the armed countdown ends. */
    private var armedEndTimeMillis: Long = 0L

    private val tick = object : Runnable {
        override fun run() {
            val label = armedLabel ?: return
            val remaining = armedEndTimeMillis - System.currentTimeMillis()
            if (remaining <= 0) {
                onCountdownFinished(label)
                return
            }
            showWorkoutNotification(label, remaining)
            handler.postDelayed(this, TICK_MILLIS)
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_SHOW_TIMER -> {
                armedLabel = intent.getStringExtra(EXTRA_LABEL)
                armedEndTimeMillis = intent.getLongExtra(EXTRA_END_TIME_MILLIS, 0L)
                handler.removeCallbacks(tick)
                tick.run()
            }
            ACTION_CLEAR_TIMER -> clearTimer()
            ACTION_STOP_SESSION -> {
                handler.removeCallbacks(tick)
                releaseBeep()
                notificationManager().cancel(WORKOUT_NOTIFICATION_ID)
                notificationManager().cancel(ALERT_NOTIFICATION_ID)
                stopSelf()
            }
            else -> {
                // ACTION_START_SESSION (and plain restarts): (re)show the
                // generic ongoing notification without touching a timer.
                armedLabel = null
                startForegroundWithNotification(buildWorkoutNotification(null))
            }
        }
        // If the process is killed, the notification disappears and the
        // Dart side recomputes state from the persisted timestamps on
        // resume; a stale notification is not sticky (ADR-0003).
        return START_NOT_STICKY
    }

    override fun onDestroy() {
        handler.removeCallbacks(tick)
        releaseBeep()
        super.onDestroy()
    }

    private fun clearTimer() {
        handler.removeCallbacks(tick)
        armedLabel = null
        updateWorkoutNotification(buildWorkoutNotification(null))
    }

    private fun onCountdownFinished(label: String) {
        armedLabel = null
        updateWorkoutNotification(buildWorkoutNotification(null))
        playBeep()
        showAlertNotification(label)
        ChannelBridge.sendTimerFinished(label)
    }

    private fun playBeep() {
        releaseBeep()
        try {
            val player = MediaPlayer.create(
                this,
                R.raw.timer_end_beep,
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_NOTIFICATION)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build(),
                0,
            ) ?: return
            beepPlayer = player
            player.setOnCompletionListener {
                it.release()
                if (beepPlayer === it) beepPlayer = null
            }
            player.start()
        } catch (_: Exception) {
            // A missing/failed sound must never crash the session; the
            // alert notification still fires (ADR-0003).
            beepPlayer = null
        }
    }

    private fun releaseBeep() {
        try {
            beepPlayer?.release()
        } catch (_: Exception) {
            // ignore — the player may already be released
        }
        beepPlayer = null
    }

    private fun startForegroundWithNotification(notification: Notification) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startForeground(
                WORKOUT_NOTIFICATION_ID,
                notification,
                android.content.pm.ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE,
            )
        } else {
            startForeground(WORKOUT_NOTIFICATION_ID, notification)
        }
    }

    private fun updateWorkoutNotification(notification: Notification) {
        notificationManager().notify(WORKOUT_NOTIFICATION_ID, notification)
    }

    private fun showWorkoutNotification(label: String, remainingMillis: Long) {
        updateWorkoutNotification(buildWorkoutNotification(label, remainingMillis))
    }

    private fun buildWorkoutNotification(
        label: String?,
        remainingMillis: Long? = null,
    ): Notification {
        val text = when {
            label == null -> "Workout in progress"
            else -> "$label — ${formatRemaining(remainingMillis ?: 0)} remaining"
        }
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_WORKOUT)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        return builder
            .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
            .setContentTitle("Workout in progress")
            .setContentText(text)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setContentIntent(openAppIntent())
            .build()
    }

    private fun showAlertNotification(label: String) {
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ALERT)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        val notification = builder
            .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
            .setContentTitle("Time's up")
            .setContentText(label)
            .setAutoCancel(true)
            .setContentIntent(openAppIntent())
            .build()
        notificationManager().notify(ALERT_NOTIFICATION_ID, notification)
    }

    private fun openAppIntent(): PendingIntent = PendingIntent.getActivity(
        this,
        0,
        Intent(this, MainActivity::class.java),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    private fun formatRemaining(remainingMillis: Long): String {
        val totalSeconds = (remainingMillis / 1000).coerceAtLeast(0)
        val minutes = totalSeconds / 60
        val seconds = totalSeconds % 60
        return "%d:%02d".format(minutes, seconds)
    }

    private fun notificationManager(): NotificationManager =
        getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

    companion object {
        private const val TICK_MILLIS = 1000L
        private const val WORKOUT_NOTIFICATION_ID = 1001
        private const val ALERT_NOTIFICATION_ID = 1002
        private const val CHANNEL_WORKOUT = "workout_session"
        private const val CHANNEL_ALERT = "workout_timer_alert"

        private const val ACTION_START_SESSION = "com.meeso.anaboliq.START_SESSION"
        private const val ACTION_SHOW_TIMER = "com.meeso.anaboliq.SHOW_TIMER"
        private const val ACTION_CLEAR_TIMER = "com.meeso.anaboliq.CLEAR_TIMER"
        private const val ACTION_STOP_SESSION = "com.meeso.anaboliq.STOP_SESSION"

        private const val EXTRA_LABEL = "label"
        private const val EXTRA_END_TIME_MILLIS = "endTimeMillis"

        private fun intent(context: Context, action: String): Intent =
            Intent(context, WorkoutTimerService::class.java).setAction(action)

        fun startSession(context: Context) {
            context.startForegroundService(intent(context, ACTION_START_SESSION))
        }

        fun showTimer(context: Context, label: String, endTimeMillis: Long) {
            context.startService(
                intent(context, ACTION_SHOW_TIMER)
                    .putExtra(EXTRA_LABEL, label)
                    .putExtra(EXTRA_END_TIME_MILLIS, endTimeMillis),
            )
        }

        fun clearTimer(context: Context) {
            context.startService(intent(context, ACTION_CLEAR_TIMER))
        }

        fun stopSession(context: Context) {
            context.startService(intent(context, ACTION_STOP_SESSION))
        }

        fun ensureNotificationChannels(context: Context) {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
            val manager =
                context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val workout = NotificationChannel(
                CHANNEL_WORKOUT,
                "Workout session",
                NotificationManager.IMPORTANCE_DEFAULT,
            ).apply {
                description = "Ongoing notification while a workout is running"
                setShowBadge(false)
            }
            val alert = NotificationChannel(
                CHANNEL_ALERT,
                "Timer end signal",
                NotificationManager.IMPORTANCE_DEFAULT,
            ).apply {
                description = "Fires when a set countdown reaches zero"
                setShowBadge(false)
            }
            manager.createNotificationChannel(workout)
            manager.createNotificationChannel(alert)
        }
    }

    /**
     * The Dart-side bridge: registers the method channel on the app's
     * binary messenger, routes Dart→native method calls to the service
     * companion helpers, and forwards native→Dart `timerFinished` events
     * to the engine (registered by [MainActivity]).
     */
    object ChannelBridge {
        const val CHANNEL_NAME = "com.meeso.anaboliq/workout_timer"

        private val messengerRef = AtomicReference<BinaryMessenger?>()

        fun register(messenger: BinaryMessenger, context: Context) {
            messengerRef.set(messenger)
            ensureNotificationChannels(context)
            MethodChannel(messenger, CHANNEL_NAME).setMethodCallHandler { call, result ->
                when (call.method) {
                    "startSession" -> {
                        startSession(context)
                        result.success(null)
                    }
                    "showTimer" -> {
                        val label = call.argument<String>("label") ?: ""
                        val endTime = (call.argument<Number>("endTimeMillis") ?: 0).toLong()
                        showTimer(context, label, endTime)
                        result.success(null)
                    }
                    "clearTimer" -> {
                        clearTimer(context)
                        result.success(null)
                    }
                    "stopSession" -> {
                        stopSession(context)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        }

        /** Native→Dart: the countdown reached zero (UI-refresh hint only). */
        fun sendTimerFinished(label: String) {
            val messenger = messengerRef.get() ?: return
            MethodChannel(messenger, CHANNEL_NAME).invokeMethod(
                "timerFinished",
                mapOf("label" to label),
            )
        }
    }
}
