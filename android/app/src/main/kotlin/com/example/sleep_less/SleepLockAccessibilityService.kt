package com.example.sleep_less

import android.accessibilityservice.AccessibilityService
import android.content.Context
import android.content.Intent
import android.util.Log
import android.view.accessibility.AccessibilityEvent
import java.util.Calendar

class SleepLockAccessibilityService : AccessibilityService() {

    companion object {
        private const val TAG = "ACCESSIBILITY"

        fun isEnabled(context: Context): Boolean {
            val enabledServices = android.provider.Settings.Secure.getString(
                context.contentResolver,
                android.provider.Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES
            ) ?: return false
            val myComponentName = "${context.packageName}/${SleepLockAccessibilityService::class.java.canonicalName}"
            val isServiceEnabled = enabledServices.contains(myComponentName) || enabledServices.contains(context.packageName)
            Log.d(TAG, "[ACCESSIBILITY] Enabled = $isServiceEnabled")
            return isServiceEnabled
        }

        fun openSettings(context: Context) {
            Log.d(TAG, "[ACCESSIBILITY] Opening Accessibility settings")
            val intent = Intent(android.provider.Settings.ACTION_ACCESSIBILITY_SETTINGS).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK
            }
            context.startActivity(intent)
        }
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event == null) return
        if (event.eventType != AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED) return

        val packageName = event.packageName?.toString() ?: return

        // Ignore events from our own app or phone dialer
        if (packageName == applicationContext.packageName ||
            packageName.contains("dialer") ||
            packageName.contains("telecom") ||
            packageName.contains("incallui")
        ) {
            return
        }

        val prefs = applicationContext.getSharedPreferences("sleep_lock_prefs", Context.MODE_PRIVATE)
        val isSleepActive = prefs.getBoolean("is_sleep_active", false)

        if (!isSleepActive) return

        val startHour = prefs.getInt("start_hour", 22)
        val startMinute = prefs.getInt("start_minute", 30)
        val endHour = prefs.getInt("end_hour", 0)
        val endMinute = prefs.getInt("end_minute", 30)

        if (isCurrentTimeInWindow(startHour, startMinute, endHour, endMinute)) {
            Log.d(TAG, "[ACCESSIBILITY] App change detected to $packageName during active sleep period.")
            relaunchSleepLock()
        }
    }

    override fun onInterrupt() {
        Log.d(TAG, "[ACCESSIBILITY] Service interrupted")
    }

    private fun relaunchSleepLock() {
        try {
            val intent = Intent(applicationContext, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_SINGLE_TOP or
                        Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            startActivity(intent)
            Log.d(TAG, "[ACCESSIBILITY] Relaunched MainActivity black sleep screen")
        } catch (e: Exception) {
            Log.w(TAG, "[ACCESSIBILITY] Activity launch restricted by OS: ${e.message}")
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
