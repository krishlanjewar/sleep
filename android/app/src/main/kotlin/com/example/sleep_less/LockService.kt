package com.example.sleep_less

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import android.util.Log
import androidx.core.app.NotificationCompat
import java.util.Calendar

/**
 * LockService
 * ═══════════
 * The persistent foreground service that is the backbone of Sleep Lock.
 *
 * Responsibilities:
 *   1. Runs as a foreground service so the OS cannot kill it for memory.
 *   2. Activates Kiosk Mode (Lock Task) when called by AlarmReceiver.
 *   3. Deactivates Kiosk Mode when the sleep window ends.
 *   4. Reschedules the next AlarmManager alarm after each activation/deactivation.
 *   5. Holds a WakeLock during kiosk to keep the screen on.
 *
 * Lifecycle:
 *   START_LOCK → acquireWakeLock → startForeground → notifyMainActivity(lock=true)
 *   STOP_LOCK  → releaseWakeLock → notifyMainActivity(lock=false) → reschedule
 *
 * Communication with Flutter:
 *   Uses a LocalBroadcastManager-style approach via a static callback that
 *   MainActivity registers. This avoids coupling the service to Flutter engine
 *   lifecycle (the engine may not be running during boot recovery).
 */
class LockService : Service() {

    companion object {
        private const val TAG = "LockService"

        // ── Intent action constants ───────────────────────────────────────────
        const val ACTION_START_LOCK = "com.sleeplock.app.ACTION_LOCK_START"
        const val ACTION_STOP_LOCK  = "com.sleeplock.app.ACTION_LOCK_END"
        const val ACTION_STATUS     = "com.sleeplock.app.ACTION_STATUS"

        // ── Notification ─────────────────────────────────────────────────────
        private const val CHANNEL_ID         = "sleep_lock_channel"
        private const val NOTIFICATION_ID    = 1001
        private const val CHANNEL_NAME       = "Sleep Lock Monitor"

        // ── SharedPreferences keys (mirror of Dart constants) ─────────────────
        const val PREFS_NAME           = "sleep_lock_prefs"
        const val KEY_SCHEDULE_ENABLED = "schedule_enabled"
        const val KEY_START_HOUR       = "start_hour"
        const val KEY_START_MINUTE     = "start_minute"
        const val KEY_END_HOUR         = "end_hour"
        const val KEY_END_MINUTE       = "end_minute"

        // ── Static callback for MainActivity communication ─────────────────────
        /**
         * MainActivity registers this callback so the service can trigger
         * Flutter-side lock/unlock UI without a direct reference to the Activity.
         * Nullable — set to null when MainActivity is destroyed.
         */
        var onKioskStateChanged: ((isLocked: Boolean) -> Unit)? = null

        /** True while kiosk mode is active. Read by MainActivity for initial state. */
        var isKioskActive: Boolean = false
            private set

        /**
         * Checks whether the current time falls within the configured sleep window.
         * Called by BootReceiver to determine if auto-lock should apply after reboot.
         *
         * @param prefs The SharedPreferences instance with schedule config.
         * @return true if now is within [startHour:startMinute, endHour:endMinute]
         */
        fun isWithinSleepWindow(prefs: SharedPreferences): Boolean {
            val enabled      = prefs.getBoolean(KEY_SCHEDULE_ENABLED, false)
            if (!enabled) return false

            val startHour    = prefs.getInt(KEY_START_HOUR, 22)
            val startMinute  = prefs.getInt(KEY_START_MINUTE, 30)
            val endHour      = prefs.getInt(KEY_END_HOUR, 6)
            val endMinute    = prefs.getInt(KEY_END_MINUTE, 0)

            val now = Calendar.getInstance()
            val currentMinutes = now.get(Calendar.HOUR_OF_DAY) * 60 + now.get(Calendar.MINUTE)
            val startMinutes   = startHour * 60 + startMinute
            val endMinutes     = endHour * 60 + endMinute

            // Handle overnight window (e.g. 22:30 → 06:00)
            return if (startMinutes > endMinutes) {
                currentMinutes >= startMinutes || currentMinutes < endMinutes
            } else {
                // Same-day window (e.g. 02:00 → 08:00)
                currentMinutes in startMinutes until endMinutes
            }
        }
    }

    // ── Wake lock ─────────────────────────────────────────────────────────────
    private var wakeLock: PowerManager.WakeLock? = null

    override fun onBind(intent: Intent?): IBinder? = null  // Not a bound service

    // ──────────────────────────────────────────────────────────────────────────
    // SERVICE LIFECYCLE
    // ──────────────────────────────────────────────────────────────────────────

    override fun onCreate() {
        super.onCreate()
        Log.i(TAG, "LockService created")
        createNotificationChannel()
    }

    /**
     * Entry point for all service commands.
     *
     * START_NOT_STICKY: If the OS kills the service, it will NOT restart it
     * automatically. We rely on AlarmManager to restart it at schedule time.
     * This is intentional — we don't want a ghost service running forever.
     */
    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        Log.i(TAG, "onStartCommand: action=${intent?.action}")

        when (intent?.action) {
            ACTION_START_LOCK -> handleStartLock()
            ACTION_STOP_LOCK  -> handleStopLock()
            ACTION_STATUS     -> { /* MainActivity polls status via static isKioskActive */ }
            else              -> {
                // Started without action (e.g., from BootReceiver status check)
                // Check if we should be locked right now
                val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                if (isWithinSleepWindow(prefs)) {
                    handleStartLock()
                } else {
                    // Not in sleep window — start foreground briefly then stop
                    startForeground(NOTIFICATION_ID, buildNotification(isLocked = false))
                    scheduleNextAlarm()
                    stopSelf()
                }
            }
        }

        return START_NOT_STICKY
    }

    override fun onDestroy() {
        super.onDestroy()
        Log.i(TAG, "LockService destroyed")
        releaseWakeLockSafely()
    }

    // ──────────────────────────────────────────────────────────────────────────
    // LOCK / UNLOCK HANDLERS
    // ──────────────────────────────────────────────────────────────────────────

    /**
     * Activates kiosk mode:
     *   1. Becomes a foreground service (persistent, immune to memory pressure)
     *   2. Acquires WakeLock to keep screen on
     *   3. Notifies MainActivity to show the lock screen UI and call startLockTask()
     *   4. Configures DPM lock task policies (requires Device Owner)
     */
    private fun handleStartLock() {
        Log.i(TAG, "Activating kiosk mode")

        // Must call startForeground before any other work to avoid ANR/FGS violations
        startForeground(NOTIFICATION_ID, buildNotification(isLocked = true))

        // Acquire WakeLock: PARTIAL keeps CPU on; SCREEN_BRIGHT would keep screen on
        // We use FULL to keep screen on showing our lock UI
        acquireWakeLock()

        // Configure Device Owner kiosk policies
        DevicePolicyHelper.configureLockTaskFeatures(this)
        DevicePolicyHelper.setKioskAllowedPackages(this, getSystemDialerPackage())
        DevicePolicyHelper.disableStatusBar(this)

        // Signal Flutter layer — MainActivity will call startLockTask()
        isKioskActive = true
        onKioskStateChanged?.invoke(true)

        Log.i(TAG, "Kiosk mode activated")
    }

    /**
     * Deactivates kiosk mode:
     *   1. Releases WakeLock
     *   2. Re-enables status bar
     *   3. Notifies MainActivity to call stopLockTask()
     *   4. Reschedules the next sleep alarm
     *   5. Stops the foreground service
     */
    private fun handleStopLock() {
        Log.i(TAG, "Deactivating kiosk mode")

        DevicePolicyHelper.enableStatusBar(this)
        releaseWakeLockSafely()

        // Signal Flutter layer — MainActivity will call stopLockTask()
        isKioskActive = false
        onKioskStateChanged?.invoke(false)

        // Update notification to "monitoring" state
        updateNotification(isLocked = false)

        // Schedule next alarm cycle
        scheduleNextAlarm()

        Log.i(TAG, "Kiosk mode deactivated — next alarm scheduled")

        // Service work is done — stop self (AlarmManager will restart us next cycle)
        stopForeground(STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    // ──────────────────────────────────────────────────────────────────────────
    // ALARM SCHEDULING
    // ──────────────────────────────────────────────────────────────────────────

    /**
     * Schedules the next exact alarm based on the saved schedule.
     *
     * Uses AlarmManager.setExactAndAllowWhileIdle() which fires even when the
     * device is in Doze mode (idle). This is critical for sleep-time reliability.
     *
     * The alarm targets are:
     *   - If currently outside sleep window → schedule LOCK_START alarm
     *   - If currently inside sleep window  → schedule LOCK_END alarm
     *
     * Alarm types:
     *   RTC_WAKEUP: Uses real-time clock, wakes device from sleep.
     *   We use RTC_WAKEUP because we need to fire at a wall-clock time.
     */
    private fun scheduleNextAlarm() {
        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        if (!prefs.getBoolean(KEY_SCHEDULE_ENABLED, false)) {
            Log.i(TAG, "Schedule disabled — no alarm scheduled")
            return
        }

        val startHour   = prefs.getInt(KEY_START_HOUR, 22)
        val startMinute = prefs.getInt(KEY_START_MINUTE, 30)
        val endHour     = prefs.getInt(KEY_END_HOUR, 6)
        val endMinute   = prefs.getInt(KEY_END_MINUTE, 0)

        val alarmManager = getSystemService(Context.ALARM_SERVICE) as AlarmManager

        if (isWithinSleepWindow(prefs)) {
            // Currently locked → schedule the END alarm
            scheduleExactAlarm(
                alarmManager, ACTION_STOP_LOCK, endHour, endMinute,
                requestCode = 2
            )
        } else {
            // Currently unlocked → schedule the START alarm
            scheduleExactAlarm(
                alarmManager, ACTION_START_LOCK, startHour, startMinute,
                requestCode = 1
            )
        }
    }

    /**
     * Sets a single exact alarm for the given hour:minute on the next occurrence.
     *
     * "Next occurrence" means:
     *   - If the target time is in the future today → fire today
     *   - If the target time has already passed today → fire tomorrow
     *
     * @param requestCode Unique PendingIntent request code (1=start, 2=end)
     */
    private fun scheduleExactAlarm(
        alarmManager: AlarmManager,
        action: String,
        hour: Int,
        minute: Int,
        requestCode: Int
    ) {
        val target = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, hour)
            set(Calendar.MINUTE, minute)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
            // If target time already passed today, advance to tomorrow
            if (timeInMillis <= System.currentTimeMillis()) {
                add(Calendar.DAY_OF_YEAR, 1)
            }
        }

        val intent = Intent(this, AlarmReceiver::class.java).apply {
            this.action = action
        }
        val pendingIntent = PendingIntent.getBroadcast(
            this,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        // setExactAndAllowWhileIdle fires even in Doze mode — required for reliability
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            alarmManager.setExactAndAllowWhileIdle(
                AlarmManager.RTC_WAKEUP,
                target.timeInMillis,
                pendingIntent
            )
        } else {
            alarmManager.setExact(
                AlarmManager.RTC_WAKEUP,
                target.timeInMillis,
                pendingIntent
            )
        }

        Log.i(TAG, "Exact alarm scheduled: action=$action at ${target.time}")
    }

    // ──────────────────────────────────────────────────────────────────────────
    // WAKE LOCK
    // ──────────────────────────────────────────────────────────────────────────

    /**
     * Acquires a SCREEN_BRIGHT_WAKE_LOCK to keep screen on during kiosk mode.
     *
     * The 8-hour timeout is a safety net. The sleep schedule's end alarm will
     * release the wake lock well before this fires in normal operation.
     *
     * NOTE: Deprecated SCREEN flags still work on Android 11+ for Device Owner
     * apps; they just generate a warning. The alternative (WindowManager flags)
     * must be set from an Activity, which we also do in MainActivity.
     */
    @Suppress("DEPRECATION")
    private fun acquireWakeLock() {
        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
        wakeLock = pm.newWakeLock(
            PowerManager.FULL_WAKE_LOCK or
            PowerManager.ACQUIRE_CAUSES_WAKEUP or
            PowerManager.ON_AFTER_RELEASE,
            "SleepLock::KioskWakeLock"
        ).also {
            it.acquire(8 * 60 * 60 * 1000L) // 8 hours max
        }
        Log.i(TAG, "WakeLock acquired")
    }

    private fun releaseWakeLockSafely() {
        wakeLock?.let {
            if (it.isHeld) {
                it.release()
                Log.i(TAG, "WakeLock released")
            }
        }
        wakeLock = null
    }

    // ──────────────────────────────────────────────────────────────────────────
    // NOTIFICATION
    // ──────────────────────────────────────────────────────────────────────────

    /**
     * Creates the notification channel for Android 8+ (Oreo required channels).
     * Importance.LOW prevents the notification sound from playing on each update.
     */
    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                CHANNEL_NAME,
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Sleep Lock schedule monitoring"
                setShowBadge(false)
            }
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.createNotificationChannel(channel)
        }
    }

    private fun buildNotification(isLocked: Boolean): Notification {
        val contentText = if (isLocked) {
            "🔒 Sleep Lock active — kiosk mode on"
        } else {
            "🌙 Sleep Lock monitoring your schedule"
        }

        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("Sleep Lock")
            .setContentText(contentText)
            .setSmallIcon(android.R.drawable.ic_lock_idle_lock)
            .setOngoing(true)       // Cannot be dismissed by user swipe
            .setForegroundServiceBehavior(NotificationCompat.FOREGROUND_SERVICE_IMMEDIATE)
            .build()
    }

    private fun updateNotification(isLocked: Boolean) {
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        nm.notify(NOTIFICATION_ID, buildNotification(isLocked))
    }

    // ──────────────────────────────────────────────────────────────────────────
    // HELPERS
    // ──────────────────────────────────────────────────────────────────────────

    /**
     * Queries the PackageManager for the default phone dialer package.
     *
     * We whitelist this package in Lock Task Mode so that the user can reach
     * the dialer for emergency calls without being able to navigate to other apps.
     *
     * The dialer is whitelisted as a lock task package but NOT as our app —
     * the user can open it from our Emergency Call button, use it, and the
     * system returns them to our lock screen when they exit the dialer.
     */
    private fun getSystemDialerPackage(): String? {
        val dialIntent = Intent(Intent.ACTION_DIAL)
        val resolveInfo = packageManager.resolveActivity(dialIntent, 0)
        return resolveInfo?.activityInfo?.packageName?.also {
            Log.i(TAG, "System dialer package: $it")
        }
    }
}
