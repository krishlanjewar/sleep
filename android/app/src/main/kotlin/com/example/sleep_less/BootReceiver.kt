package com.example.sleep_less

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log
import java.util.Calendar

class BootReceiver : BroadcastReceiver() {

    companion object {
        private const val TAG = "BOOT"
    }

    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action
        Log.d(TAG, "[BOOT] Received boot broadcast: $action")

        if (action == Intent.ACTION_BOOT_COMPLETED || action == "android.intent.action.LOCKED_BOOT_COMPLETED") {
            val prefs = context.getSharedPreferences("sleep_lock_prefs", Context.MODE_PRIVATE)

            val startHour = prefs.getInt("start_hour", 22)
            val startMinute = prefs.getInt("start_minute", 30)
            val endHour = prefs.getInt("end_hour", 0)
            val endMinute = prefs.getInt("end_minute", 30)
            val isEnabled = prefs.getBoolean("schedule_enabled", true)

            if (!isEnabled) {
                Log.d(TAG, "[BOOT] Schedule disabled by user, skipping alarm recovery")
                return
            }

            Log.d(TAG, "[BOOT] Restoring alarms for schedule $startHour:$startMinute -> $endHour:$endMinute")
            val alarmScheduler = AlarmScheduler(context)
            alarmScheduler.scheduleSleepAlarms(startHour, startMinute, endHour, endMinute)

            val isInsideWindow = isCurrentTimeInWindow(startHour, startMinute, endHour, endMinute)
            Log.d(TAG, "[BOOT] Current time inside sleep window: $isInsideWindow")

            if (isInsideWindow) {
                prefs.edit()
                    .putBoolean("is_sleep_active", true)
                    .putString("sleep_state", "SLEEP_ACTIVE")
                    .apply()

                SleepLockForegroundService.startService(context)

                val adminManager = DeviceAdminManager(context)
                if (adminManager.isDeviceAdminActive()) {
                    Log.d(TAG, "[BOOT] Device Admin active, locking device after boot recovery")
                    adminManager.lockNow()
                } else {
                    Log.w(TAG, "[BOOT] Device Admin not active after boot")
                }
            } else {
                prefs.edit()
                    .putBoolean("is_sleep_active", false)
                    .putString("sleep_state", "NORMAL")
                    .apply()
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
            currentMinutes >= startMinutes || currentMinutes <= endMinutes
        }
    }
}
