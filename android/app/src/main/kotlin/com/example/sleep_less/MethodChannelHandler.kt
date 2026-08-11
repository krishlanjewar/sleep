package com.example.sleep_less

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.util.Log
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class MethodChannelHandler(
    private val activity: Activity,
    private val context: Context
) : MethodChannel.MethodCallHandler {

    companion object {
        private const val TAG = "METHOD_CHANNEL"
        const val CHANNEL_NAME = "com.sleeplock.app/channel"
    }

    private val deviceAdminManager = DeviceAdminManager(activity)
    private val alarmScheduler = AlarmScheduler(context)

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        Log.d(TAG, "[METHOD_CHANNEL] Handling call: ${call.method}")

        try {
            when (call.method) {
                "isDeviceAdminActive" -> {
                    result.success(deviceAdminManager.isDeviceAdminActive())
                }

                "requestDeviceAdmin" -> {
                    deviceAdminManager.requestDeviceAdmin(activity)
                    result.success(true)
                }

                "lockDevice" -> {
                    val success = deviceAdminManager.lockNow()
                    result.success(success)
                }

                "openDeviceAdminSettings" -> {
                    deviceAdminManager.openDeviceAdminSettings()
                    result.success(true)
                }

                "isExactAlarmAllowed" -> {
                    result.success(alarmScheduler.canScheduleExactAlarms())
                }

                "openExactAlarmSettings" -> {
                    alarmScheduler.openExactAlarmSettings()
                    result.success(true)
                }

                "isAccessibilityEnabled" -> {
                    result.success(SleepLockAccessibilityService.isEnabled(context))
                }

                "openAccessibilitySettings" -> {
                    SleepLockAccessibilityService.openSettings(context)
                    result.success(true)
                }

                "saveSchedule" -> {
                    val startHour = call.argument<Int>("startHour") ?: 22
                    val startMinute = call.argument<Int>("startMinute") ?: 30
                    val endHour = call.argument<Int>("endHour") ?: 0
                    val endMinute = call.argument<Int>("endMinute") ?: 30

                    val prefs = context.getSharedPreferences("sleep_lock_prefs", Context.MODE_PRIVATE)
                    prefs.edit()
                        .putInt("start_hour", startHour)
                        .putInt("start_minute", startMinute)
                        .putInt("end_hour", endHour)
                        .putInt("end_minute", endMinute)
                        .apply()

                    alarmScheduler.scheduleSleepAlarms(startHour, startMinute, endHour, endMinute)
                    result.success(true)
                }

                "startSleepLock" -> {
                    val prefs = context.getSharedPreferences("sleep_lock_prefs", Context.MODE_PRIVATE)
                    prefs.edit()
                        .putBoolean("is_sleep_active", true)
                        .putString("sleep_state", "SLEEP_ACTIVE")
                        .apply()

                    SleepLockForegroundService.startService(context)
                    val locked = deviceAdminManager.lockNow()
                    result.success(locked)
                }

                "stopSleepLock" -> {
                    val prefs = context.getSharedPreferences("sleep_lock_prefs", Context.MODE_PRIVATE)
                    prefs.edit()
                        .putBoolean("is_sleep_active", false)
                        .putString("sleep_state", "NORMAL")
                        .apply()

                    SleepLockForegroundService.stopService(context)
                    alarmScheduler.cancelAlarms()
                    result.success(true)
                }

                "cancelSchedule" -> {
                    alarmScheduler.cancelAlarms()
                    val prefs = context.getSharedPreferences("sleep_lock_prefs", Context.MODE_PRIVATE)
                    prefs.edit().putBoolean("schedule_enabled", false).apply()
                    result.success(true)
                }

                "getSleepLockStatus" -> {
                    val prefs = context.getSharedPreferences("sleep_lock_prefs", Context.MODE_PRIVATE)
                    val statusMap = mapOf(
                        "isDeviceAdminActive" to deviceAdminManager.isDeviceAdminActive(),
                        "isExactAlarmAllowed" to alarmScheduler.canScheduleExactAlarms(),
                        "isAccessibilityEnabled" to SleepLockAccessibilityService.isEnabled(context),
                        "isSleepActive" to prefs.getBoolean("is_sleep_active", false),
                        "sleepState" to (prefs.getString("sleep_state", "NORMAL") ?: "NORMAL"),
                        "startHour" to prefs.getInt("start_hour", 22),
                        "startMinute" to prefs.getInt("start_minute", 30),
                        "endHour" to prefs.getInt("end_hour", 0),
                        "endMinute" to prefs.getInt("end_minute", 30)
                    )
                    result.success(statusMap)
                }

                "openEmergencyDialer" -> {
                    val intent = Intent(Intent.ACTION_DIAL).apply {
                        data = Uri.parse("tel:112")
                        flags = Intent.FLAG_ACTIVITY_NEW_TASK
                    }
                    context.startActivity(intent)
                    result.success(true)
                }

                else -> {
                    result.notImplemented()
                }
            }
        } catch (e: Exception) {
            Log.e(TAG, "[METHOD_CHANNEL] Error executing method ${call.method}", e)
            result.error("METHOD_ERROR", e.message, null)
        }
    }
}
