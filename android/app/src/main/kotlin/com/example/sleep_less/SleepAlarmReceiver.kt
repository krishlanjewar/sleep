package com.example.sleep_less

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log
import java.util.Calendar

class SleepAlarmReceiver : BroadcastReceiver() {

    companion object {
        private const val TAG = "ALARM"
    }

    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action
        Log.d(TAG, "[ALARM] SleepAlarmReceiver triggered with action: $action")

        val prefs = context.getSharedPreferences("sleep_lock_prefs", Context.MODE_PRIVATE)

        when (action) {
            AlarmScheduler.ACTION_LOCK_START -> {
                Log.d(TAG, "[ALARM] Sleep start alarm fired at ${System.currentTimeMillis()}")
                val startHour = prefs.getInt("start_hour", 22)
                val startMinute = prefs.getInt("start_minute", 30)
                val endHour = prefs.getInt("end_hour", 0)
                val endMinute = prefs.getInt("end_minute", 30)

                val isInsideWindow = isCurrentTimeInWindow(startHour, startMinute, endHour, endMinute)
                Log.d(TAG, "[ALARM] Inside sleep window check: $isInsideWindow")

                val adminManager = DeviceAdminManager(context)
                val isAdminActive = adminManager.isDeviceAdminActive()
                Log.d(TAG, "[DEVICE_ADMIN] Active = $isAdminActive")

                if (isAdminActive) {
                    prefs.edit()
                        .putBoolean("is_sleep_active", true)
                        .putString("sleep_state", "SLEEP_ACTIVE")
                        .apply()

                    // Start foreground monitoring service
                    SleepLockForegroundService.startService(context)

                    // Execute device lock
                    Log.d(TAG, "[SLEEP_LOCK] Locking device")
                    adminManager.lockNow()
                } else {
                    Log.w(TAG, "[SLEEP_LOCK] Cannot lock: Device Administrator permission missing!")
                    prefs.edit()
                        .putString("sleep_state", "DEVICE_ADMIN_MISSING")
                        .apply()
                }
            }

            AlarmScheduler.ACTION_LOCK_END -> {
                Log.d(TAG, "[ALARM] Sleep end alarm fired at ${System.currentTimeMillis()}")
                prefs.edit()
                    .putBoolean("is_sleep_active", false)
                    .putString("sleep_state", "NORMAL")
                    .apply()

                // Stop foreground monitoring service
                SleepLockForegroundService.stopService(context)
                Log.d(TAG, "[SLEEP_LOCK] Sleep lock ended. Normal usage resumed.")
            }
        }
    }

    private fun isCurrentTimeInWindow(
        startHour: Int,
        startMinute: Int,
        endHour: Int,
        endMinute: Int
    ): Boolean {
        val now = Calendar.getInstance()
        val currentMinutes = now.get(Calendar.HOUR_OF_DAY) * 60 + now.get(Calendar.MINUTE)
        val startMinutes = startHour * 60 + startMinute
        val endMinutes = endHour * 60 + endMinute

        return if (startMinutes <= endMinutes) {
            currentMinutes in startMinutes..endMinutes
        } else {
            // Overnight schedule e.g. 22:30 -> 00:30
            currentMinutes >= startMinutes || currentMinutes <= endMinutes
        }
    }
}
