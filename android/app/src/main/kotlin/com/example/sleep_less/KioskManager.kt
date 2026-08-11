package com.example.sleep_less

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.util.Log

/**
 * KioskManager
 * ════════════
 * Dedicated Kiosk Manager layer that reuses existing Device Owner infrastructure
 * (DevicePolicyHelper, SleepLockAdminReceiver, DevicePolicyManager).
 */
class KioskManager(private val context: Context) {

    companion object {
        private const val TAG = "KioskManager"
    }

    /** Returns true if app is Device Owner. */
    fun isDeviceOwner(): Boolean = DevicePolicyHelper.isDeviceOwner(context)

    /** Returns true if kiosk mode is currently active. */
    fun isKioskActive(): Boolean = LockService.isKioskActive

    /**
     * Configures Lock Task packages, Lock Task features, and user restrictions idempotently.
     */
    fun configureKiosk(): Boolean {
        if (!isDeviceOwner()) {
            Log.w(TAG, "[KIOSK] Cannot configure: app is not Device Owner")
            return false
        }

        return try {
            val dialerPackage = getSystemDialerPackage()
            DevicePolicyHelper.setKioskAllowedPackages(context, dialerPackage)
            DevicePolicyHelper.configureLockTaskFeatures(context)
            DevicePolicyHelper.applyUserRestrictions(context)
            Log.i(TAG, "[KIOSK] Kiosk configuration applied successfully")
            true
        } catch (e: Exception) {
            Log.e(TAG, "[KIOSK] Failed to configure kiosk mode", e)
            false
        }
    }

    /**
     * Activates Lock Task Mode for the target activity.
     */
    fun startKiosk(activity: Activity): Boolean {
        if (!isDeviceOwner()) {
            Log.w(TAG, "[KIOSK] Cannot start kiosk mode: not Device Owner")
            return false
        }

        return try {
            configureKiosk()
            DevicePolicyHelper.disableStatusBar(context)
            activity.startLockTask()
            Log.i(TAG, "[KIOSK] Lock Task Mode started successfully")
            true
        } catch (e: Exception) {
            Log.e(TAG, "[KIOSK] Failed to start Lock Task Mode", e)
            false
        }
    }

    /**
     * Deactivates Lock Task Mode.
     */
    fun stopKiosk(activity: Activity): Boolean {
        return try {
            activity.stopLockTask()
            DevicePolicyHelper.enableStatusBar(context)
            DevicePolicyHelper.clearUserRestrictions(context)
            Log.i(TAG, "[KIOSK] Lock Task Mode stopped successfully")
            true
        } catch (e: Exception) {
            Log.e(TAG, "[KIOSK] Failed to stop Lock Task Mode", e)
            false
        }
    }

    /**
     * Verifies and recovers Kiosk mode state on Activity resume or process restart.
     */
    fun verifyKioskState(activity: Activity) {
        if (isKioskActive() && isDeviceOwner()) {
            Log.d(TAG, "[KIOSK] Verifying active kiosk state on resume")
            DevicePolicyHelper.disableStatusBar(context)
            try {
                activity.startLockTask()
            } catch (e: Exception) {
                Log.w(TAG, "[KIOSK] Kiosk re-anchor startLockTask exception: ${e.message}")
            }
        }
    }

    private fun getSystemDialerPackage(): String? {
        return try {
            val intent = Intent(Intent.ACTION_DIAL)
            val info = context.packageManager.resolveActivity(intent, PackageManager.MATCH_DEFAULT_ONLY)
            info?.activityInfo?.packageName
        } catch (e: Exception) {
            Log.w(TAG, "[KIOSK] Could not query system dialer package", e)
            null
        }
    }
}
