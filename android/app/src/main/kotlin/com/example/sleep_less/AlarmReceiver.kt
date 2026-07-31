package com.example.sleep_less

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.util.Log

/**
 * AlarmReceiver
 * ═════════════
 * Receives exact AlarmManager broadcasts and delegates to LockService.
 *
 * Android's AlarmManager cannot start a service directly (background start
 * restrictions from Android 8+). The correct pattern is:
 *   AlarmManager → BroadcastReceiver (this) → startForegroundService(LockService)
 *
 * This receiver handles two actions:
 *   ACTION_LOCK_START: Sleep window begins → activate kiosk mode
 *   ACTION_LOCK_END:   Sleep window ends   → deactivate kiosk mode
 *
 * The receiver executes on the main thread and must complete quickly.
 * All heavy work is delegated to LockService immediately.
 *
 * Declared in AndroidManifest.xml with android:exported="false" because
 * we never want external apps to trigger our lock actions.
 */
class AlarmReceiver : BroadcastReceiver() {

    companion object {
        private const val TAG = "AlarmReceiver"
    }

    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action
        Log.i(TAG, "Alarm received: $action")

        // Validate this is one of our expected actions
        if (action != LockService.ACTION_START_LOCK && action != LockService.ACTION_STOP_LOCK) {
            Log.w(TAG, "Unknown action: $action — ignoring")
            return
        }

        // Forward the action directly to LockService
        val serviceIntent = Intent(context, LockService::class.java).apply {
            this.action = action
        }

        // Android 8+ requires startForegroundService for background service starts
        // LockService MUST call startForeground() within 5 seconds of this call
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            context.startForegroundService(serviceIntent)
        } else {
            context.startService(serviceIntent)
        }

        Log.i(TAG, "LockService triggered for action: $action")
    }
}
