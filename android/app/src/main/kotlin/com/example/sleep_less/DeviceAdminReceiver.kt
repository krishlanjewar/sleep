package com.example.sleep_less

import android.app.admin.DeviceAdminReceiver
import android.content.Context
import android.content.Intent
import android.util.Log

class DeviceAdminReceiver : DeviceAdminReceiver() {

    companion object {
        private const val TAG = "DEVICE_ADMIN"
    }

    override fun onEnabled(context: Context, intent: Intent) {
        super.onEnabled(context, intent)
        Log.d(TAG, "[DEVICE_ADMIN] Device Administrator enabled successfully")
        val prefs = context.getSharedPreferences("sleep_lock_prefs", Context.MODE_PRIVATE)
        prefs.edit().putBoolean("device_admin_active", true).apply()
    }

    override fun onDisabled(context: Context, intent: Intent) {
        super.onDisabled(context, intent)
        Log.d(TAG, "[DEVICE_ADMIN] Device Administrator disabled by user")
        val prefs = context.getSharedPreferences("sleep_lock_prefs", Context.MODE_PRIVATE)
        prefs.edit().putBoolean("device_admin_active", false).apply()
    }

    override fun onDisableRequested(context: Context, intent: Intent): CharSequence {
        Log.d(TAG, "[DEVICE_ADMIN] Device Administrator disable requested")
        return "Disabling Device Administrator will disable Sleep Lock protection."
    }
}
