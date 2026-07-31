package com.example.sleep_less

import android.app.admin.DeviceAdminReceiver
import android.content.Context
import android.content.Intent
import android.util.Log

/**
 * SleepLockAdminReceiver
 * ══════════════════════
 * The central Device Admin component for Sleep Lock.
 *
 * This receiver is declared in AndroidManifest.xml as a DeviceAdminReceiver,
 * and referenced by the device_admin.xml policy file. It serves as the
 * binding point between the Android Device Policy Manager (DPM) and this app.
 *
 * When this app is provisioned as Device Owner via:
 *   adb shell dpm set-device-owner com.example.sleep_less/.SleepLockAdminReceiver
 *
 * The system grants this component elevated privileges that include:
 *   - Full Lock Task Mode (kiosk) with no escape route for the user
 *   - Status bar / notification shade disabling
 *   - Setting allowed lock task packages
 *   - Controlling device configuration changes
 *
 * Without Device Owner, Lock Task Mode is only "pinned" mode — the user can
 * escape by holding Back + Recents, making kiosk mode trivially bypassable.
 */
class SleepLockAdminReceiver : DeviceAdminReceiver() {

    companion object {
        private const val TAG = "SleepLockAdmin"
    }

    /**
     * Called when the user has successfully enabled this app as a Device Administrator.
     *
     * NOTE: This is distinct from Device Owner. Device Admin can be enabled by the
     * user through Settings → Security. Device Owner must be set via ADB or MDM.
     * For kiosk mode to work fully, Device Owner is required.
     */
    override fun onEnabled(context: Context, intent: Intent) {
        super.onEnabled(context, intent)
        Log.i(TAG, "Device Admin enabled for Sleep Lock")
    }

    /**
     * Called before the user is about to disable Device Admin for this app.
     *
     * As Device Owner, this callback is never called because the OS prevents
     * removing Device Owner status through the Settings UI. The user would need
     * to use ADB: `adb shell dpm remove-active-admin`
     *
     * Returns: null to allow disabling (not applicable as Device Owner),
     * or a CharSequence warning message to show the user before disabling.
     */
    override fun onDisableRequested(context: Context, intent: Intent): CharSequence {
        Log.w(TAG, "Device Admin disable requested — app is Device Owner, cannot disable via UI")
        return "Sleep Lock is set as Device Owner. To remove it, use ADB: " +
               "adb shell dpm remove-active-admin com.example.sleep_less/.SleepLockAdminReceiver"
    }

    /**
     * Called when Device Admin has been disabled.
     *
     * Under Device Owner this should never fire through normal UI flows.
     * Logs the event for diagnostic purposes.
     */
    override fun onDisabled(context: Context, intent: Intent) {
        super.onDisabled(context, intent)
        Log.w(TAG, "Device Admin disabled for Sleep Lock — kiosk protection removed")
    }

    /**
     * Called when the device enters Lock Task Mode (kiosk activation).
     * Logs for diagnostics; business logic lives in LockService.
     */
    override fun onLockTaskModeEntering(context: Context, intent: Intent, pkg: String) {
        super.onLockTaskModeEntering(context, intent, pkg)
        Log.i(TAG, "Lock Task Mode entering for package: $pkg")
    }

    /**
     * Called when the device exits Lock Task Mode (kiosk deactivation).
     * Logs for diagnostics; business logic lives in LockService.
     */
    override fun onLockTaskModeExiting(context: Context, intent: Intent) {
        super.onLockTaskModeExiting(context, intent)
        Log.i(TAG, "Lock Task Mode exiting")
    }
}
