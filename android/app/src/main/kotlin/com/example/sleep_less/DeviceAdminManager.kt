package com.example.sleep_less

import android.app.Activity
import android.app.admin.DevicePolicyManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.provider.Settings
import android.util.Log

class DeviceAdminManager(private val context: Context) {

    companion object {
        private const val TAG = "DEVICE_ADMIN"
    }

    private val devicePolicyManager: DevicePolicyManager =
        context.getSystemService(Context.DEVICE_POLICY_SERVICE) as DevicePolicyManager

    private val adminComponent: ComponentName =
        ComponentName(context, DeviceAdminReceiver::class.java)

    /**
     * Returns true if Sleep Lock is active as a Device Administrator.
     */
    fun isDeviceAdminActive(): Boolean {
        val isActive = devicePolicyManager.isAdminActive(adminComponent)
        Log.d(TAG, "[DEVICE_ADMIN] Active = $isActive")
        return isActive
    }

    /**
     * Requests Device Administrator privileges via Android's official ACTION_ADD_DEVICE_ADMIN intent.
     */
    fun requestDeviceAdmin(activity: Activity) {
        if (isDeviceAdminActive()) {
            Log.d(TAG, "[DEVICE_ADMIN] Device Administrator is already active")
            return
        }
        Log.d(TAG, "[DEVICE_ADMIN] Launching ACTION_ADD_DEVICE_ADMIN intent")
        val intent = Intent(DevicePolicyManager.ACTION_ADD_DEVICE_ADMIN).apply {
            putExtra(DevicePolicyManager.EXTRA_DEVICE_ADMIN, adminComponent)
            putExtra(
                DevicePolicyManager.EXTRA_ADD_EXPLANATION,
                "Sleep Lock requires Device Administrator permission to lock your phone screen at your scheduled sleep time."
            )
        }
        activity.startActivity(intent)
    }

    /**
     * Locks the screen immediately using DevicePolicyManager.lockNow().
     */
    fun lockNow(): Boolean {
        if (!isDeviceAdminActive()) {
            Log.w(TAG, "[DEVICE_ADMIN] Cannot lock: Device Administrator not active")
            return false
        }
        return try {
            Log.d(TAG, "[SLEEP_LOCK] Locking device via lockNow()")
            devicePolicyManager.lockNow()
            Log.d(TAG, "[SLEEP_LOCK] lockNow() called successfully")
            true
        } catch (e: Exception) {
            Log.e(TAG, "[SLEEP_LOCK] Failed to execute lockNow()", e)
            false
        }
    }

    /**
     * Opens system Device Admin / Security settings for manual deactivation.
     */
    fun openDeviceAdminSettings() {
        Log.d(TAG, "[DEVICE_ADMIN] Opening Device Admin settings")
        val intent = Intent(Settings.ACTION_SECURITY_SETTINGS).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK
        }
        context.startActivity(intent)
    }
}
