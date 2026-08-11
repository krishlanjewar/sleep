package com.example.sleep_less

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import android.provider.Settings
import android.util.Log
import java.util.Calendar

class AlarmScheduler(private val context: Context) {

    companion object {
        private const val TAG = "ALARM"
        const val ACTION_LOCK_START = "com.sleeplock.app.ACTION_LOCK_START"
        const val ACTION_LOCK_END = "com.sleeplock.app.ACTION_LOCK_END"
        private const val REQUEST_CODE_START = 1001
        private const val REQUEST_CODE_END = 1002
    }

    private val alarmManager: AlarmManager =
        context.getSystemService(Context.ALARM_SERVICE) as AlarmManager

    /**
     * Checks if exact alarm permission is available on Android 12+ (API 31+).
     */
    fun canScheduleExactAlarms(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val allowed = alarmManager.canScheduleExactAlarms()
            Log.d(TAG, "[ALARM] Exact alarm capability = $allowed")
            allowed
        } else {
            true
        }
    }

    /**
     * Opens system exact alarm settings page on Android 12+.
     */
    fun openExactAlarmSettings() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            Log.d(TAG, "[ALARM] Opening SCHEDULE_EXACT_ALARM settings")
            val intent = Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK
            }
            context.startActivity(intent)
        }
    }

    /**
     * Schedules exact start and end alarms for the configured sleep window.
     */
    fun scheduleSleepAlarms(
        startHour: Int,
        startMinute: Int,
        endHour: Int,
        endMinute: Int
    ) {
        val startMillis = calculateNextTriggerMillis(startHour, startMinute)
        val endMillis = calculateNextTriggerMillis(endHour, endMinute)

        Log.d(TAG, "[ALARM] Scheduling start alarm for $startHour:$startMinute at $startMillis")
        Log.d(TAG, "[ALARM] Scheduling end alarm for $endHour:$endMinute at $endMillis")

        scheduleExactAlarm(startMillis, ACTION_LOCK_START, REQUEST_CODE_START)
        scheduleExactAlarm(endMillis, ACTION_LOCK_END, REQUEST_CODE_END)
    }

    /**
     * Cancels both start and end alarms.
     */
    fun cancelAlarms() {
        Log.d(TAG, "[ALARM] Cancelling all scheduled sleep alarms")
        cancelAlarm(ACTION_LOCK_START, REQUEST_CODE_START)
        cancelAlarm(ACTION_LOCK_END, REQUEST_CODE_END)
    }

    private fun scheduleExactAlarm(triggerMillis: Long, actionString: String, requestCode: Int) {
        val intent = Intent(context, SleepAlarmReceiver::class.java).apply {
            action = actionString
        }
        val pendingIntent = PendingIntent.getBroadcast(
            context,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                alarmManager.setExactAndAllowWhileIdle(
                    AlarmManager.RTC_WAKEUP,
                    triggerMillis,
                    pendingIntent
                )
            } else {
                alarmManager.setExact(
                    AlarmManager.RTC_WAKEUP,
                    triggerMillis,
                    pendingIntent
                )
            }
            Log.d(TAG, "[ALARM] Alarm set successfully for action: $actionString")
        } catch (e: SecurityException) {
            Log.e(TAG, "[ALARM] SecurityException while scheduling exact alarm: ${e.message}")
        }
    }

    private fun cancelAlarm(actionString: String, requestCode: Int) {
        val intent = Intent(context, SleepAlarmReceiver::class.java).apply {
            action = actionString
        }
        val pendingIntent = PendingIntent.getBroadcast(
            context,
            requestCode,
            intent,
            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
        )
        if (pendingIntent != null) {
            alarmManager.cancel(pendingIntent)
            pendingIntent.cancel()
        }
    }

    private fun calculateNextTriggerMillis(hour: Int, minute: Int): Long {
        val calendar = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, hour)
            set(Calendar.MINUTE, minute)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }
        val now = System.currentTimeMillis()
        if (calendar.timeInMillis <= now) {
            // Schedule for tomorrow if time has already passed today
            calendar.add(Calendar.DAY_OF_YEAR, 1)
        }
        return calendar.timeInMillis
    }
}
