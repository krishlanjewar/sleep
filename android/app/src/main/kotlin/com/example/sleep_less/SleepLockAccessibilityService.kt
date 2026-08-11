// android/app/src/main/kotlin/com/example/sleep_less/SleepLockAccessibilityService.kt
//
// An AccessibilityService that prevents the screen-pinning escape gesture
// from working during active sleep hours.
//
// Strategy:
//   1. Monitor every TYPE_WINDOW_STATE_CHANGED event.
//   2. When the "Stop pinning?" / "Unpin" system dialog appears, perform
//      a BACK action to dismiss it immediately before the user can tap OK.
//   3. Signal MainActivity to immediately re-enter startLockTask().
//
// This service only intervenes when isBlockingUnpin == true (i.e. when
// the kiosk is deliberately active). It is completely dormant otherwise.
//
// MIUI note: Xiaomi uses both "Stop pinning?" (AOSP) and their own unpin
// overlay. We cast a wide net in detection to cover both.

package com.example.sleep_less

import android.accessibilityservice.AccessibilityService
import android.accessibilityservice.AccessibilityServiceInfo
import android.content.Intent
import android.provider.Settings
import android.util.Log
import android.view.accessibility.AccessibilityEvent
import java.lang.ref.WeakReference

class SleepLockAccessibilityService : AccessibilityService() {

    companion object {
        private const val TAG = "SleepLockA11y"

        /// Singleton reference — used by MainActivity to signal when kiosk
        /// activates / deactivates. WeakReference prevents Activity leaks.
        var instance: WeakReference<SleepLockAccessibilityService>? = null

        /// When true, this service actively blocks any unpin attempts.
        /// Set to true by LockService.startKiosk(), false by stopKiosk().
        @Volatile var isBlockingUnpin: Boolean = false

        // ─── Keyword sets used for dialog detection ───────────────────────
        // These are broad by design — MIUI / OEM devices use different strings.
        private val UNPIN_KEYWORDS = setOf(
            "stop pinning", "stoppin", "unpin", "screen pinning",
            "pin stop", "screen pin", "pinning off"
        )
        private val UNPIN_SOURCE_PACKAGES = setOf(
            "android",
            "com.android.systemui",
            "com.miui.home",
            "com.miui.securitycore",
            "com.miui.systemAdSolution"
        )
    }

    // ──────────────────────────────────────────────────────────────────────
    // LIFECYCLE
    // ──────────────────────────────────────────────────────────────────────

    override fun onServiceConnected() {
        instance = WeakReference(this)

        // Override info from XML config to ensure runtime settings apply.
        serviceInfo = serviceInfo?.also { info ->
            info.eventTypes  = AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED or
                               AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED
            info.feedbackType = AccessibilityServiceInfo.FEEDBACK_GENERIC
            info.flags        = AccessibilityServiceInfo.FLAG_REPORT_VIEW_IDS or
                                AccessibilityServiceInfo.FLAG_RETRIEVE_INTERACTIVE_WINDOWS
            info.notificationTimeout = 0  // React immediately
        }

        Log.i(TAG, "Sleep Lock Accessibility Service connected ✅")
    }

    override fun onDestroy() {
        Log.w(TAG, "Accessibility Service destroyed")
        instance = null
        super.onDestroy()
    }

    override fun onInterrupt() {
        Log.w(TAG, "Accessibility Service interrupted")
    }

    // ──────────────────────────────────────────────────────────────────────
    // EVENT HANDLING
    // ──────────────────────────────────────────────────────────────────────

    override fun onAccessibilityEvent(event: AccessibilityEvent) {
        // Only act when kiosk is deliberately active
        if (!isBlockingUnpin) return
        if (event.eventType != AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED) return

        val pkg  = event.packageName?.toString()?.lowercase() ?: ""
        val cls  = event.className?.toString()?.lowercase()   ?: ""
        val text = event.text?.joinToString(" ")?.lowercase() ?: ""

        Log.v(TAG, "Window changed: pkg=$pkg cls=$cls text='$text'")

        if (isUnpinDialog(pkg, cls, text)) {
            Log.w(TAG, "🚨 Unpin dialog detected — blocking! pkg=$pkg text='$text'")
            blockUnpinAttempt()
        }
    }

    // ──────────────────────────────────────────────────────────────────────
    // DETECTION LOGIC
    // ──────────────────────────────────────────────────────────────────────

    private fun isUnpinDialog(pkg: String, cls: String, text: String): Boolean {
        // Must come from a trusted system package
        val isSystemPackage = UNPIN_SOURCE_PACKAGES.any { pkg.contains(it) }
        if (!isSystemPackage) return false

        // Check if the dialog text mentions pinning-related terms
        val textMatchesUnpin = UNPIN_KEYWORDS.any { text.contains(it) }
        // OR the class is a Dialog/AlertDialog from the system
        val isDialogClass = cls.contains("dialog") || cls.contains("alert")

        return textMatchesUnpin || (isDialogClass && isSystemPackage)
    }

    // ──────────────────────────────────────────────────────────────────────
    // BLOCKING ACTION
    // ──────────────────────────────────────────────────────────────────────

    private fun blockUnpinAttempt() {
        // Step 1: Dismiss the dialog by pressing Back
        performGlobalAction(GLOBAL_ACTION_BACK)

        // Step 2: After a brief pause, signal MainActivity to re-enter kiosk
        // This handles the race where the dialog briefly exited lock task.
        android.os.Handler(mainLooper).postDelayed({
            if (isBlockingUnpin) {
                Log.i(TAG, "Re-entering lock task after blocked unpin attempt")
                MainActivity.instance?.get()?.reEnterKiosk()
            }
        }, 200)
    }
}
