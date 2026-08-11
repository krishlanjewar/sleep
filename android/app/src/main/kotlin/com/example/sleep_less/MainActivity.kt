package com.example.sleep_less

import android.os.Build
import android.os.Bundle
import android.view.View
import android.view.WindowInsets
import android.view.WindowInsetsController
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.lang.ref.WeakReference

class MainActivity : FlutterActivity() {

    companion object {
        private const val TAG = "MainActivity"
        var instance: WeakReference<MainActivity>? = null
    }

    private lateinit var channel: MethodChannel
<<<<<<< HEAD
    private lateinit var kioskManager: KioskManager

=======
    private lateinit var methodChannelHandler: MethodChannelHandler
>>>>>>> 41f79cc59fd959921292928ccdee5a1034843d0f

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate()
        instance = WeakReference(this)
        applyImmersiveMode()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        methodChannelHandler = MethodChannelHandler(this, applicationContext)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, MethodChannelHandler.CHANNEL_NAME)
        channel.setMethodCallHandler(methodChannelHandler)
    }

<<<<<<< HEAD
    // ──────────────────────────────────────────────────────────────────────────
    // ACTIVITY LIFECYCLE
    // ──────────────────────────────────────────────────────────────────────────

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        instance = WeakReference(this)

        // Register callback so LockService can notify us of kiosk state changes
        LockService.onKioskStateChanged = { isLocked ->
            runOnUiThread {
                if (isLocked) {
                    activateKioskWindowFlags()
                    tryStartLockTask()
                    // Tell the Accessibility Service to start blocking
                    SleepLockAccessibilityService.isBlockingUnpin = true
                } else {
                    deactivateKioskWindowFlags()
                    tryStopLockTask()
                    // Tell the Accessibility Service to stop blocking
                    SleepLockAccessibilityService.isBlockingUnpin = false
                }
                // Notify Flutter layer about state change
                channel.invokeMethod("onKioskStateChanged", mapOf("isLocked" to isLocked))
            }
        }

        kioskManager = KioskManager(applicationContext)

        // Apply initial kiosk state if service was already active before Activity started
        if (LockService.isKioskActive) {
            activateKioskWindowFlags()
            tryStartLockTask()
            SleepLockAccessibilityService.isBlockingUnpin = true
        }
    }

    override fun onResume() {
        super.onResume()
        if (::kioskManager.isInitialized) {
            kioskManager.verifyKioskState(this)
        }
    }


    override fun onDestroy() {
        instance = null
        super.onDestroy()
        // Clear callback to prevent memory leaks (Activity is gone)
        LockService.onKioskStateChanged = null
    }

    /**
     * Called by SleepLockAccessibilityService after it blocks an unpin attempt.
     * Re-enters lock task mode to restore the kiosk immediately.
     */
    fun reEnterKiosk() {
        if (!LockService.isKioskActive) return
        runOnUiThread {
            activateKioskWindowFlags()
            tryStartLockTask()
            Log.i(TAG, "reEnterKiosk() called — re-pinned after accessibility block")
        }
    }

    /**
     * Aggressively re-applies immersive mode when the Activity regains focus.
     *
     * On MIUI, the system sometimes restores the nav bar / status bar when the
     * Activity transitions or the screen briefly dims. We fight back here.
     */
    @Suppress("DEPRECATION")
    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus && LockService.isKioskActive) {
            applyImmersiveMode()
        }
    }

    /**
     * Hides the system navigation bar and status bar in immersive sticky mode.
     * Uses WindowInsetsController on API 30+, legacy flags on older APIs.
     */
    @Suppress("DEPRECATION")
=======
    override fun onResume() {
        super.onResume()
        applyImmersiveMode()
    }

>>>>>>> 41f79cc59fd959921292928ccdee5a1034843d0f
    private fun applyImmersiveMode() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            window.setDecorFitsSystemWindows(false)
            window.insetsController?.let { controller ->
                controller.hide(WindowInsets.Type.statusBars() or WindowInsets.Type.navigationBars())
                controller.systemBarsBehavior =
                    WindowInsetsController.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
            }
        } else {
            @Suppress("DEPRECATION")
            window.decorView.systemUiVisibility = (
<<<<<<< HEAD
                View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY
                or View.SYSTEM_UI_FLAG_LAYOUT_STABLE
                or View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION
                or View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN
                or View.SYSTEM_UI_FLAG_HIDE_NAVIGATION
                or View.SYSTEM_UI_FLAG_FULLSCREEN
            )
        }
    }

    /**
     * Prevent back press from exiting when in kiosk mode.
     * In Lock Task Mode, the back button is already blocked by the system.
     * This is a defence-in-depth measure for edge cases.
     */
    @Deprecated("Overriding deprecated onBackPressed for kiosk safety")
    override fun onBackPressed() {
        if (LockService.isKioskActive) {
            Log.d(TAG, "Back press blocked — kiosk active")
            return  // Swallow the event
        }
        super.onBackPressed()
    }

    // ──────────────────────────────────────────────────────────────────────────
    // PLATFORM CHANNEL DISPATCHER
    // ──────────────────────────────────────────────────────────────────────────

    /**
     * Central dispatcher for all Flutter → Kotlin method calls.
     *
     * Contract with Flutter (PlatformChannelService.dart):
     *   isDeviceOwner()         → Boolean
     *   isDeviceAdmin()         → Boolean
     *   isKioskActive()         → Boolean
     *   startKiosk()            → Boolean (success)
     *   stopKiosk()             → Boolean (success)
     *   saveSchedule(args)      → Boolean (success)
     *   startAlarmSchedule()    → Boolean (success)
     *   cancelAlarmSchedule()   → Boolean (success)
     *   openEmergencyDialer()   → void
     *   openExactAlarmSettings()→ void
     *   clearDeviceOwner()      → Boolean (success)
     *   canScheduleExactAlarms()→ Boolean
     */
    private fun dispatchMethodCall(call: MethodCall, result: MethodChannel.Result) {
        Log.d(TAG, "Method call: ${call.method}")
        try {
            when (call.method) {
                "isDeviceOwner"          -> result.success(DevicePolicyHelper.isDeviceOwner(this))
                "isDeviceAdmin"          -> result.success(DevicePolicyHelper.isDeviceAdmin(this))
                "isKioskActive"          -> result.success(LockService.isKioskActive)

                "startKiosk" -> {
                    activateKioskWindowFlags()
                    val started = kioskManager.startKiosk(this)
                    if (started) SleepLockAccessibilityService.isBlockingUnpin = true
                    result.success(started)
                }

                "stopKiosk" -> {
                    SleepLockAccessibilityService.isBlockingUnpin = false
                    deactivateKioskWindowFlags()
                    val stopped = kioskManager.stopKiosk(this)
                    result.success(stopped)
                }


                "isAccessibilityServiceEnabled" -> {
                    result.success(isAccessibilityServiceEnabled())
                }

                "openAccessibilitySettings" -> {
                    openAccessibilitySettings()
                    result.success(null)
                }

                "saveSchedule" -> {
                    val args = call.arguments as? Map<*, *>
                    if (args == null) {
                        result.error("INVALID_ARGS", "Expected map arguments", null)
                        return
                    }
                    saveScheduleToPrefs(args)
                    result.success(true)
                }

                "startAlarmSchedule" -> {
                    val prefs = getSharedPreferences(LockService.PREFS_NAME, Context.MODE_PRIVATE)
                    prefs.edit().putBoolean(LockService.KEY_SCHEDULE_ENABLED, true).apply()
                    scheduleNextAlarm()
                    result.success(true)
                }

                "cancelAlarmSchedule" -> {
                    val prefs = getSharedPreferences(LockService.PREFS_NAME, Context.MODE_PRIVATE)
                    prefs.edit().putBoolean(LockService.KEY_SCHEDULE_ENABLED, false).apply()
                    cancelAllAlarms()
                    result.success(true)
                }

                "openEmergencyDialer" -> {
                    openEmergencyDialer()
                    result.success(null)
                }

                "openExactAlarmSettings" -> {
                    openExactAlarmSettings()
                    result.success(null)
                }

                "clearDeviceOwner" -> {
                    val cleared = DevicePolicyHelper.clearDeviceOwner(this)
                    result.success(cleared)
                }

                "canScheduleExactAlarms" -> {
                    result.success(canScheduleExactAlarms())
                }

                else -> result.notImplemented()
            }
        } catch (e: Exception) {
            Log.e(TAG, "Method call '${call.method}' threw exception", e)
            result.error("PLATFORM_ERROR", e.message, e.stackTraceToString())
        }
    }

    // ──────────────────────────────────────────────────────────────────────────
    // KIOSK ACTIVATION
    // ──────────────────────────────────────────────────────────────────────────

    /**
     * Activates Window flags needed for kiosk display:
     *   - KEEP_SCREEN_ON: Prevents screen timeout during sleep lock
     *   - SHOW_WHEN_LOCKED: Displays above Android lock screen
     *   - DISMISS_KEYGUARD: Dismisses keyguard if not secured (no PIN)
     *
     * NOTE: For API 27+, the modern approach uses Activity methods rather than
     * window flags. We use both for maximum compatibility.
     */
    @Suppress("DEPRECATION")
    private fun activateKioskWindowFlags() {
        runOnUiThread {
            window.addFlags(
                WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON or
                WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                WindowManager.LayoutParams.FLAG_DISMISS_KEYGUARD
            )
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
                setShowWhenLocked(true)
                setTurnScreenOn(true)
            }
        }
    }

    @Suppress("DEPRECATION")
    private fun deactivateKioskWindowFlags() {
        runOnUiThread {
            window.clearFlags(
                WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON or
                WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                WindowManager.LayoutParams.FLAG_DISMISS_KEYGUARD
            )
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
                setShowWhenLocked(false)
                setTurnScreenOn(false)
            }
        }
    }

    /**
     * Calls Activity.startLockTask() to enter full kiosk mode.
     *
     * With Device Owner:
     *   - System enters "locked" (not "pinned") mode
     *   - No system UI escape route (no long-press Back+Recents gesture works)
     *   - User cannot access home, recents, status bar, or settings
     *
     * Without Device Owner:
     *   - System enters "pinned" mode
     *   - User CAN escape via long-press Back+Recents → shows "Unpin" dialog
     *
     * @return true if startLockTask() was called successfully.
     */
    private fun tryStartLockTask(): Boolean {
        return try {
            startLockTask()
            Log.i(TAG, "startLockTask() called — kiosk mode active")
            true
        } catch (e: Exception) {
            Log.e(TAG, "startLockTask() failed", e)
            false
        }
    }

    private fun tryStopLockTask(): Boolean {
        return try {
            stopLockTask()
            Log.i(TAG, "stopLockTask() called — kiosk mode deactivated")
            true
        } catch (e: Exception) {
            Log.e(TAG, "stopLockTask() failed", e)
            false
        }
    }

    // ──────────────────────────────────────────────────────────────────────────
    // ALARM MANAGEMENT
    // ──────────────────────────────────────────────────────────────────────────

    /**
     * Schedules the next appropriate alarm (start or end) based on current time.
     * Delegates to the same logic in LockService for consistency.
     */
    private fun scheduleNextAlarm() {
        val prefs = getSharedPreferences(LockService.PREFS_NAME, Context.MODE_PRIVATE)
        val startHour   = prefs.getInt(LockService.KEY_START_HOUR, 22)
        val startMinute = prefs.getInt(LockService.KEY_START_MINUTE, 30)
        val endHour     = prefs.getInt(LockService.KEY_END_HOUR, 6)
        val endMinute   = prefs.getInt(LockService.KEY_END_MINUTE, 0)

        val alarmManager = getSystemService(Context.ALARM_SERVICE) as AlarmManager

        val isInWindow = LockService.isWithinSleepWindow(prefs)
        if (isInWindow) {
            scheduleExactAlarm(alarmManager, LockService.ACTION_STOP_LOCK, endHour, endMinute, 2)
        } else {
            scheduleExactAlarm(alarmManager, LockService.ACTION_START_LOCK, startHour, startMinute, 1)
        }
    }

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
            if (timeInMillis <= System.currentTimeMillis()) {
                add(Calendar.DAY_OF_YEAR, 1)
            }
=======
                    View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY
                            or View.SYSTEM_UI_FLAG_LAYOUT_STABLE
                            or View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION
                            or View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN
                            or View.SYSTEM_UI_FLAG_HIDE_NAVIGATION
                            or View.SYSTEM_UI_FLAG_FULLSCREEN
                    )
>>>>>>> 41f79cc59fd959921292928ccdee5a1034843d0f
        }

        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
    }
}
