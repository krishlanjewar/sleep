package com.example.sleep_less

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.util.Log

/**
 * BootReceiver
 * ════════════
 * Handles device boot completion to restore Sleep Lock state.
 *
 * Why this is needed:
 *   AlarmManager alarms are cancelled when the device powers off. Without a
 *   BootReceiver, Sleep Lock would silently stop working after every reboot,
 *   defeating its purpose as a discipline tool.
 *
 * What this does on boot:
 *   1. Reads the saved schedule from SharedPreferences.
 *   2. If the schedule is disabled → does nothing.
 *   3. If the current time is within the sleep window → starts LockService
 *      with ACTION_START_LOCK to immediately activate kiosk mode.
 *   4. If outside the sleep window → starts LockService without an action
 *      so it can reschedule the next alarm and then stop itself.
 *
 * Registered actions in AndroidManifest.xml:
 *   - android.intent.action.BOOT_COMPLETED       (after full user unlock)
 *   - android.intent.action.LOCKED_BOOT_COMPLETED (Direct Boot, before unlock)
 *
 * NOTE: SharedPreferences used here must be device-encrypted (Context.MODE_PRIVATE
 * is device-encrypted by default on Android 7+). If we needed user-encrypted
 * storage, we'd use ContextCompat.createDeviceProtectedStorageContext().
 */
class BootReceiver : BroadcastReceiver() {

    companion object {
        private const val TAG = "BootReceiver"
    }

    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action
        Log.i(TAG, "Boot event received: $action")

        // Only handle the two boot actions we registered for
        if (action != Intent.ACTION_BOOT_COMPLETED &&
            action != "android.intent.action.LOCKED_BOOT_COMPLETED") {
            Log.w(TAG, "Unexpected action: $action — ignoring")
            return
        }

        val prefs = context.getSharedPreferences(LockService.PREFS_NAME, Context.MODE_PRIVATE)
        val isEnabled = prefs.getBoolean(LockService.KEY_SCHEDULE_ENABLED, false)

        if (!isEnabled) {
            Log.i(TAG, "Schedule disabled — no action on boot")
            return
        }

        Log.i(TAG, "Schedule is enabled — evaluating sleep window")

        // Start LockService; it will decide whether to lock or just reschedule
        val serviceIntent = Intent(context, LockService::class.java).apply {
            if (LockService.isWithinSleepWindow(prefs)) {
                Log.i(TAG, "Currently within sleep window — starting LOCK")
                this.action = LockService.ACTION_START_LOCK
            } else {
                Log.i(TAG, "Outside sleep window — rescheduling alarm")
                // No action → service will reschedule and stop
            }
        }

        // Use startForegroundService on Android 8+ to avoid background start limits
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            context.startForegroundService(serviceIntent)
        } else {
            context.startService(serviceIntent)
        }

        Log.i(TAG, "LockService started from boot")
    }
}
