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
import android.text.SpannableStringBuilder
import android.text.Spanned
import android.text.style.ForegroundColorSpan
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.atomic.AtomicBoolean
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
 *   notification is updated once a second via a Handler loop. At zero the
 *   service plays a bundled beep (`res/raw/timer_end_beep.wav`) via
 *   MediaPlayer on the default notification stream, posts a
 *   normal-importance "Time's up" notification (tap opens MainActivity) and
 *   calls back `timerFinished {label}` to Dart — an alert only, never the
 *   source of truth.
 * - `updateSession {elapsedMillis, doneExercises, totalExercises,
 *   currentExercise, timerArmed, timerRemainingMillis}` (TASK-0019) — the
 *   live session content for the ongoing notification: total elapsed time,
 *   done/total exercises and the current exercise. While `timerArmed` is
 *   true the elapsed segment is replaced by the countdown (this service's
 *   own armed countdown when ticking, else the pushed
 *   `timerRemainingMillis`) and rendered in an accent color. Dart pushes on
 *   state changes and at ~1/s for the elapsed refresh; the persisted timer
 *   timestamps stay the source of truth (ADR-0003).
 * - `clearTimer {}` — disarms the countdown; the notification returns to
 *   the elapsed state.
 * - `stopSession {}` — stops the service and removes the notification.
 *
 * The ongoing notification renders (title + content text): "Workout in
 * progress" / "<time> · <done>/<total> done · <current exercise>". Before
 * the first `updateSession` push it falls back to the plain generic text.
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

    /** Latest session content pushed from Dart; `null` before the first push. */
    private var sessionInfo: SessionInfo? = null

    private val tick = object : Runnable {
        override fun run() {
            val label = armedLabel ?: return
            val remaining = armedEndTimeMillis - System.currentTimeMillis()
            if (remaining <= 0) {
                onCountdownFinished(label)
                return
            }
            updateWorkoutNotification(buildWorkoutNotification())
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
            ACTION_UPDATE_SESSION -> {
                sessionInfo = SessionInfo(
                    elapsedMillis = intent.getLongExtra(EXTRA_ELAPSED_MILLIS, 0L),
                    doneExercises = intent.getIntExtra(EXTRA_DONE_EXERCISES, 0),
                    totalExercises = intent.getIntExtra(EXTRA_TOTAL_EXERCISES, 0),
                    currentExercise = intent.getStringExtra(EXTRA_CURRENT_EXERCISE) ?: "",
                    timerArmed = intent.getBooleanExtra(EXTRA_TIMER_ARMED, false),
                    timerRemainingMillis = intent.getLongExtra(
                        EXTRA_TIMER_REMAINING_MILLIS,
                        0L,
                    ),
                )
                updateWorkoutNotification(buildWorkoutNotification())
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
                // generic ongoing notification without touching a timer —
                // and without carrying a previous session's info over.
                armedLabel = null
                sessionInfo = null
                startForegroundWithNotification(buildWorkoutNotification())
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
        // The countdown was cancelled: never keep showing one (the next Dart
        // push carries the fresh armed flag, TASK-0019).
        sessionInfo = sessionInfo?.copy(timerArmed = false)
        updateWorkoutNotification(buildWorkoutNotification())
    }

    private fun onCountdownFinished(label: String) {
        armedLabel = null
        // The countdown is over — back to the elapsed time until the next
        // Dart push arrives with the fresh armed flag (TASK-0019).
        sessionInfo = sessionInfo?.copy(timerArmed = false)
        updateWorkoutNotification(buildWorkoutNotification())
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

    private fun buildWorkoutNotification(): Notification {
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_WORKOUT)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        return builder
            .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
            .setContentTitle("Workout in progress")
            .setContentText(workoutContentText())
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setContentIntent(openAppIntent())
            .build()
    }

    /**
     * The ongoing notification's content text (TASK-0019): the decided
     * "<time> · <done>/<total> done · <current exercise>" line, where
     * `<time>` is the live countdown (accent-colored) while a set countdown
     * is armed, else the total elapsed time. Before the first
     * `updateSession` push this is the plain generic text (as before the
     * richer content existed).
     */
    private fun workoutContentText(): CharSequence {
        val info = sessionInfo ?: return "Workout in progress"
        val text = SpannableStringBuilder()
        if (info.timerArmed) {
            val remaining = if (armedLabel != null) {
                // This service's own countdown is armed: the freshest value —
                // the Handler tick recomputes it from the end timestamp every
                // second, even while the app is backgrounded.
                armedEndTimeMillis - System.currentTimeMillis()
            } else {
                // Countdown per the persisted timestamps but not armed here
                // (e.g. right after a re-entry): the pushed remaining value.
                info.timerRemainingMillis
            }
            val countdownStart = text.length
            text.append(formatRemaining(remaining.coerceAtLeast(0L)))
            text.setSpan(
                ForegroundColorSpan(ACCENT_COLOR),
                countdownStart,
                text.length,
                Spanned.SPAN_EXCLUSIVE_EXCLUSIVE,
            )
        } else {
            text.append(formatElapsed(info.elapsedMillis))
        }
        text.append(" · ${info.doneExercises}/${info.totalExercises} done")
        if (info.currentExercise.isNotEmpty()) {
            text.append(" · ").append(info.currentExercise)
        }
        return text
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

    /** Total elapsed time as "mm:ss", or "h:mm:ss" past one hour — the same
     * format the in-workout header uses. */
    private fun formatElapsed(elapsedMillis: Long): String {
        val totalSeconds = (elapsedMillis / 1000).coerceAtLeast(0)
        val hours = totalSeconds / 3600
        val minutes = (totalSeconds % 3600) / 60
        val seconds = totalSeconds % 60
        val mmss = "%02d:%02d".format(minutes, seconds)
        return if (hours > 0) "%d:%s".format(hours, mmss) else mmss
    }

    private fun notificationManager(): NotificationManager =
        getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

    /** Immutable snapshot of the session content pushed via `updateSession`. */
    private data class SessionInfo(
        val elapsedMillis: Long,
        val doneExercises: Int,
        val totalExercises: Int,
        val currentExercise: String,
        val timerArmed: Boolean,
        val timerRemainingMillis: Long,
    )

    companion object {
        private const val TICK_MILLIS = 1000L
        private const val WORKOUT_NOTIFICATION_ID = 1001
        private const val ALERT_NOTIFICATION_ID = 1002
        private const val CHANNEL_WORKOUT = "workout_session"
        private const val CHANNEL_ALERT = "workout_timer_alert"

        /** Accent color of the countdown segment: the app's Material teal
         * seed color (`ColorScheme.fromSeed(Colors.teal)`, lib/app.dart). */
        private val ACCENT_COLOR = 0xFF009688.toInt()

        private const val ACTION_START_SESSION = "com.meeso.anaboliq.START_SESSION"
        private const val ACTION_SHOW_TIMER = "com.meeso.anaboliq.SHOW_TIMER"
        private const val ACTION_UPDATE_SESSION = "com.meeso.anaboliq.UPDATE_SESSION"
        private const val ACTION_CLEAR_TIMER = "com.meeso.anaboliq.CLEAR_TIMER"
        private const val ACTION_STOP_SESSION = "com.meeso.anaboliq.STOP_SESSION"

        private const val EXTRA_LABEL = "label"
        private const val EXTRA_END_TIME_MILLIS = "endTimeMillis"
        private const val EXTRA_ELAPSED_MILLIS = "elapsedMillis"
        private const val EXTRA_DONE_EXERCISES = "doneExercises"
        private const val EXTRA_TOTAL_EXERCISES = "totalExercises"
        private const val EXTRA_CURRENT_EXERCISE = "currentExercise"
        private const val EXTRA_TIMER_ARMED = "timerArmed"
        private const val EXTRA_TIMER_REMAINING_MILLIS = "timerRemainingMillis"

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

        fun updateSession(
            context: Context,
            elapsedMillis: Long,
            doneExercises: Int,
            totalExercises: Int,
            currentExercise: String,
            timerArmed: Boolean,
            timerRemainingMillis: Long,
        ) {
            context.startService(
                intent(context, ACTION_UPDATE_SESSION)
                    .putExtra(EXTRA_ELAPSED_MILLIS, elapsedMillis)
                    .putExtra(EXTRA_DONE_EXERCISES, doneExercises)
                    .putExtra(EXTRA_TOTAL_EXERCISES, totalExercises)
                    .putExtra(EXTRA_CURRENT_EXERCISE, currentExercise)
                    .putExtra(EXTRA_TIMER_ARMED, timerArmed)
                    .putExtra(EXTRA_TIMER_REMAINING_MILLIS, timerRemainingMillis),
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
     *
     * [sessionActive] marks the session lifecycle: actions other than
     * `startSession` are ignored while no session is running, so a late
     * notification update can never resurrect a stopped service's
     * notification (the Dart-side sync stops at the same lifecycle points,
     * but this guard closes the race at the process boundary).
     */
    object ChannelBridge {
        const val CHANNEL_NAME = "com.meeso.anaboliq/workout_timer"

        private val messengerRef = AtomicReference<BinaryMessenger?>()
        private val sessionActive = AtomicBoolean(false)

        fun register(messenger: BinaryMessenger, context: Context) {
            messengerRef.set(messenger)
            ensureNotificationChannels(context)
            MethodChannel(messenger, CHANNEL_NAME).setMethodCallHandler { call, result ->
                when (call.method) {
                    "startSession" -> {
                        sessionActive.set(true)
                        startSession(context)
                        result.success(null)
                    }
                    "showTimer" -> {
                        if (sessionActive.get()) {
                            val label = call.argument<String>("label") ?: ""
                            val endTime = (call.argument<Number>("endTimeMillis") ?: 0).toLong()
                            showTimer(context, label, endTime)
                        }
                        result.success(null)
                    }
                    "updateSession" -> {
                        if (sessionActive.get()) {
                            updateSession(
                                context,
                                (call.argument<Number>("elapsedMillis") ?: 0).toLong(),
                                (call.argument<Number>("doneExercises") ?: 0).toInt(),
                                (call.argument<Number>("totalExercises") ?: 0).toInt(),
                                call.argument<String>("currentExercise") ?: "",
                                call.argument<Boolean>("timerArmed") ?: false,
                                (call.argument<Number>("timerRemainingMillis") ?: 0).toLong(),
                            )
                        }
                        result.success(null)
                    }
                    "clearTimer" -> {
                        if (sessionActive.get()) clearTimer(context)
                        result.success(null)
                    }
                    "stopSession" -> {
                        sessionActive.set(false)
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
