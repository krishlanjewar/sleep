package com.example.sleep_less

import android.app.admin.DevicePolicyManager
import android.content.ComponentName
import android.content.Context
import android.os.Build
import android.util.Log

/**
 * DevicePolicyHelper
 * ══════════════════
 * Singleton wrapper around Android's DevicePolicyManager (DPM).
 *
 * Centralises all Device Owner / Device Admin API calls so that the rest of
 * the codebase (MainActivity, LockService) never touches DPM directly.
 *
 * Design decisions:
 *   - Object (Kotlin singleton) because DPM is a system service — one instance
 *     is sufficient and it avoids repeated `getSystemService` calls.
 *   - All public methods are safe to call even when NOT Device Owner; they
 *     log a warning and return gracefully rather than throwing.
 *   - Status bar disabling requires API 23+ and Device Owner; guarded accordingly.
 *
 * Android Enterprise reference:
 *   https://developer.android.com/work/dpc/dedicated-devices/lock-task-mode
 */
object DevicePolicyHelper {

    private const val TAG = "DevicePolicyHelper"

    /** The ComponentName of our DeviceAdminReceiver, required for most DPM calls. */
    fun getAdminComponent(context: Context): ComponentName =
        ComponentName(context, SleepLockAdminReceiver::class.java)

    /**
     * Returns the system DevicePolicyManager service.
     * Kotlin's lazy delegation would require a Context, so we take it as a param.
     */
    private fun getDpm(context: Context): DevicePolicyManager =
        context.getSystemService(Context.DEVICE_POLICY_SERVICE) as DevicePolicyManager

    // ──────────────────────────────────────────────────────────────────────────
    // STATUS CHECKS
    // ──────────────────────────────────────────────────────────────────────────

    /**
     * Returns true if this app is the active Device Owner.
     *
     * Device Owner is a privileged app mode set via ADB:
     *   adb shell dpm set-device-owner com.example.sleep_less/.SleepLockAdminReceiver
     *
     * Without Device Owner, Lock Task Mode is merely "pinned" mode and the user
     * can escape with the Back+Recents long-press gesture.
     */
    fun isDeviceOwner(context: Context): Boolean {
        return try {
            getDpm(context).isDeviceOwnerApp(context.packageName)
        } catch (e: Exception) {
            Log.e(TAG, "Error checking Device Owner status", e)
            false
        }
    }

    /**
     * Returns true if this app has Device Admin privileges (lower than Device Owner).
     * Device Admin can be granted by the user in Settings → Security, while
     * Device Owner requires ADB provisioning.
     */
    fun isDeviceAdmin(context: Context): Boolean {
        return try {
            getDpm(context).isAdminActive(getAdminComponent(context))
        } catch (e: Exception) {
            Log.e(TAG, "Error checking Device Admin status", e)
            false
        }
    }

    // ──────────────────────────────────────────────────────────────────────────
    // LOCK TASK MODE (KIOSK)
    // ──────────────────────────────────────────────────────────────────────────

    /**
     * Sets the list of packages that are permitted to run in Lock Task Mode.
     *
     * This is the Device Owner gate for full kiosk mode. Without this call,
     * Activity.startLockTask() will only enable "pinned" mode with an escape route.
     * With this call (as Device Owner), the user CANNOT exit unless the app calls
     * Activity.stopLockTask() or DPM.clearPackagePersistentPreferredActivities().
     *
     * We allow:
     *   1. Our own package (the lock screen)
     *   2. The system dialer (for emergency calls only)
     *
     * @param dialer The system dialer package name (queried at runtime via PackageManager)
     */
    fun setKioskAllowedPackages(context: Context, dialer: String?) {
        if (!isDeviceOwner(context)) {
            Log.w(TAG, "setKioskAllowedPackages: not Device Owner — skipping")
            return
        }
        val dpm = getDpm(context)
        val admin = getAdminComponent(context)
        val packages = mutableListOf(context.packageName)
        if (!dialer.isNullOrBlank()) {
            packages.add(dialer)
            Log.i(TAG, "Added dialer to lock task whitelist: $dialer")
        }
        try {
            dpm.setLockTaskPackages(admin, packages.toTypedArray())
            Log.i(TAG, "Lock task packages set: $packages")
        } catch (e: Exception) {
            Log.e(TAG, "Failed to set lock task packages", e)
        }
    }

    /**
     * Disables the status bar (notification shade + quick settings) during kiosk.
     *
     * Requires: Device Owner + API 23+
     *
     * NOTE: On some OEM builds (e.g., Samsung with Knox), this may not fully
     * suppress the status bar. This is an OEM limitation, not an API limitation.
     */
    fun disableStatusBar(context: Context) {
        if (!isDeviceOwner(context)) {
            Log.w(TAG, "disableStatusBar: not Device Owner — skipping")
            return
        }
        try {
            val dpm = getDpm(context)
            val admin = getAdminComponent(context)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                @Suppress("DEPRECATION") // Still the correct API for Device Owner kiosk
                dpm.setStatusBarDisabled(admin, true)
                Log.i(TAG, "Status bar disabled")
            }
        } catch (e: Exception) {
            Log.e(TAG, "Failed to disable status bar", e)
        }
    }

    /**
     * Re-enables the status bar when kiosk mode ends.
     * Mirrors disableStatusBar() exactly — both must be called as a pair.
     */
    fun enableStatusBar(context: Context) {
        if (!isDeviceOwner(context)) return
        try {
            val dpm = getDpm(context)
            val admin = getAdminComponent(context)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                @Suppress("DEPRECATION")
                dpm.setStatusBarDisabled(admin, false)
                Log.i(TAG, "Status bar re-enabled")
            }
        } catch (e: Exception) {
            Log.e(TAG, "Failed to re-enable status bar", e)
        }
    }

    /**
     * Configures Lock Task Mode features for Device Owner kiosk.
     *
     * LOCK_TASK_FEATURE_NONE prevents ALL features (home, recents, notifications,
     * global actions, system info). This gives the strictest kiosk experience.
     *
     * We deliberately keep LOCK_TASK_FEATURE_KEYGUARD (bit 16) OFF so that
     * the system keyguard is bypassed — our lock screen handles it instead.
     *
     * Requires API 28+ (Android 9+).
     */
    fun configureLockTaskFeatures(context: Context) {
        if (!isDeviceOwner(context)) {
            Log.w(TAG, "configureLockTaskFeatures: not Device Owner — skipping")
            return
        }
        try {
            val dpm = getDpm(context)
            val admin = getAdminComponent(context)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                // Disable all lock task features for maximum kiosk isolation
                dpm.setLockTaskFeatures(
                    admin,
                    DevicePolicyManager.LOCK_TASK_FEATURE_NONE
                )
                Log.i(TAG, "Lock task features set to NONE (full kiosk)")
            }
        } catch (e: Exception) {
            Log.e(TAG, "Failed to configure lock task features", e)
        }
    }

    // ──────────────────────────────────────────────────────────────────────────
    // USER RESTRICTIONS FOR KIOSK MODE
    // ──────────────────────────────────────────────────────────────────────────

    /**
     * Applies standard DPC user restrictions to prevent settings escape routes.
     *
     * Restrictions added:
     *   - DISALLOW_SAFE_BOOT: Prevents bypassing kiosk via safe mode boot
     *   - DISALLOW_FACTORY_RESET: Prevents resetting device from system settings
     *   - DISALLOW_ADD_USER: Prevents creating guest or secondary user accounts
     *   - DISALLOW_MOUNT_PHYSICAL_MEDIA: Prevents external storage mounting
     */
    fun applyUserRestrictions(context: Context) {
        if (!isDeviceOwner(context)) {
            Log.w(TAG, "applyUserRestrictions: not Device Owner — skipping")
            return
        }
        try {
            val dpm = getDpm(context)
            val admin = getAdminComponent(context)
            dpm.addUserRestriction(admin, android.os.UserManager.DISALLOW_SAFE_BOOT)
            dpm.addUserRestriction(admin, android.os.UserManager.DISALLOW_FACTORY_RESET)
            dpm.addUserRestriction(admin, android.os.UserManager.DISALLOW_ADD_USER)
            dpm.addUserRestriction(admin, android.os.UserManager.DISALLOW_MOUNT_PHYSICAL_MEDIA)
            Log.i(TAG, "Kiosk user restrictions applied successfully")
        } catch (e: Exception) {
            Log.e(TAG, "Failed to apply user restrictions", e)
        }
    }

    /**
     * Clears kiosk user restrictions.
     */
    fun clearUserRestrictions(context: Context) {
        if (!isDeviceOwner(context)) return
        try {
            val dpm = getDpm(context)
            val admin = getAdminComponent(context)
            dpm.clearUserRestriction(admin, android.os.UserManager.DISALLOW_SAFE_BOOT)
            dpm.clearUserRestriction(admin, android.os.UserManager.DISALLOW_FACTORY_RESET)
            dpm.clearUserRestriction(admin, android.os.UserManager.DISALLOW_ADD_USER)
            dpm.clearUserRestriction(admin, android.os.UserManager.DISALLOW_MOUNT_PHYSICAL_MEDIA)
            Log.i(TAG, "Kiosk user restrictions cleared")
        } catch (e: Exception) {
            Log.e(TAG, "Failed to clear user restrictions", e)
        }
    }

    // ──────────────────────────────────────────────────────────────────────────
    // DEVICE OWNER REMOVAL
    // ──────────────────────────────────────────────────────────────────────────

    /**
     * Clears Device Owner status programmatically.
     *
     * IMPORTANT: Android does NOT allow silent Device Owner removal. This method
     * calls clearDeviceOwnerApp() which is only callable by the Device Owner app
     * itself, and results in PERMANENT removal of Device Owner privileges.
     *
     * After this call:
     *   1. The app loses all Device Owner privileges immediately.
     *   2. Kiosk mode (Lock Task) is no longer enforceable.
     *   3. The app CAN be uninstalled normally.
     *
     * This is intentionally only called after the user completes the multi-step
     * escape hatch flow with exact text confirmation.
     *
     * @return true if removal succeeded, false otherwise.
     */
    fun clearDeviceOwner(context: Context): Boolean {
        if (!isDeviceOwner(context)) {
            Log.w(TAG, "clearDeviceOwner: not Device Owner — nothing to clear")
            return false
        }
        return try {
            getDpm(context).clearDeviceOwnerApp(context.packageName)
            Log.i(TAG, "Device Owner cleared successfully")
            true
        } catch (e: Exception) {
            Log.e(TAG, "Failed to clear Device Owner", e)
            false
        }
    }
}

