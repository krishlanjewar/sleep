# Sleep Lock – Setup & Device Owner Provisioning Guide

## Overview

Sleep Lock requires **Android Device Owner** status to enable full kiosk mode. Without Device Owner, the app can only use "pinned" mode, which users can escape by long-pressing Back + Recents.

Device Owner is an Android Enterprise concept where one app is granted elevated system privileges. It can only be set **before accounts are added to the device**, via ADB.

---

## Prerequisites

### Tools required
- [Android SDK Platform Tools](https://developer.android.com/studio/releases/platform-tools) (for `adb`)
- USB cable
- A computer with a USB port

### Device requirements
- Android 11+ (API 30+)
- **Factory reset or fresh device** (no Google accounts added yet)
- USB debugging enabled

---

## Step 1 – Prepare the Device

> ⚠️ **IMPORTANT**: Device Owner can only be set when there are **no accounts** on the device. If your device already has a Google account, you must factory reset it first.

1. Factory reset the device if it has any accounts:
   - `Settings → General Management → Reset → Factory Data Reset`

2. Complete Android setup **WITHOUT signing into Google** (skip the Google account step entirely).

3. Enable Developer Options:
   - `Settings → About Phone → tap "Build Number" 7 times`

4. Enable USB Debugging:
   - `Settings → Developer Options → USB Debugging → ON`

5. (Optional) Enable `Stay awake` in Developer Options to keep screen on during setup.

---

## Step 2 – Build and Install the App

### Option A: From source

```bash
# Clone/navigate to the project
cd sleep_less

# Get Flutter dependencies
flutter pub get

# Build and install debug APK
flutter run --debug
```

### Option B: Install pre-built APK

```bash
adb install sleep_lock.apk
```

---

## Step 3 – Verify ADB Connection

```bash
# Confirm device is visible
adb devices

# Expected output:
# List of devices attached
# XXXXXXXX    device
```

If you see `unauthorized`, check the device screen and tap "Allow" on the USB debugging prompt.

---

## Step 4 – Set Device Owner (⚡ Critical Step)

```bash
adb shell dpm set-device-owner com.example.sleep_less/.SleepLockAdminReceiver
```

### Expected output
```
Success: Device owner set to package com.example.sleep_less
```

### If you get an error
```
java.lang.IllegalStateException: Not allowed to set the device owner because there are already several users on the device
```
→ Factory reset the device. There must be **no Google accounts** and **no secondary users**.

```
java.lang.IllegalStateException: Not allowed to set the device owner because there are already several users on the device
```
→ Remove all accounts: `Settings → Accounts → [tap each account] → Remove account`

---

## Step 5 – Verify Device Owner is Active

```bash
adb shell dpm list-owners
```

Expected output:
```
Profile owner (User 0):
  (none)
Device owner:
  Package: com.example.sleep_less
  User ID: 0
```

---

## Step 6 – Grant Exact Alarm Permission (Android 12+)

On Android 12 and above, exact alarms require explicit user grant:

```bash
# Option A: Grant via ADB (recommended for setup)
adb shell appops set com.example.sleep_less SCHEDULE_EXACT_ALARM allow

# Option B: Grant via Settings UI
# Settings → Apps → Sleep Lock → Alarms & Reminders → Allow
```

Or use the in-app prompt — the app will guide you to the correct Settings page if permission is not granted.

---

## Step 7 – Grant Battery Optimisation Exclusion

For reliable alarm firing during sleep (Doze mode), exclude from battery optimisation:

```bash
adb shell dumpsys deviceidle whitelist +com.example.sleep_less
```

Or in Settings:
- `Settings → Battery → Battery Optimisation → All Apps → Sleep Lock → Don't optimise`

---

## Step 8 – First Launch

1. Open Sleep Lock from the app drawer.
2. You should see ✅ **"Device Owner active — Full kiosk mode enabled"** banner.
3. Set your sleep start and end times.
4. Tap **"Enable Sleep Schedule"**.
5. The app will schedule an exact alarm for tonight's start time.

---

## Testing Kiosk Mode Immediately

To test without waiting for tonight:

1. Set start time to **now + 2 minutes**.
2. Enable the schedule.
3. Wait — the alarm will fire in ~2 minutes.
4. The device will enter kiosk mode.

**To exit kiosk during testing:**
```bash
adb shell am broadcast -a com.sleeplock.app.ACTION_LOCK_END
```

---

## Removing Device Owner

Use the in-app **Settings → Remove Sleep Lock** flow, which:
1. Asks you to type an exact confirmation phrase.
2. Shows a final confirmation dialog.
3. Calls `DevicePolicyManager.clearDeviceOwnerApp()`.
4. Displays ADB removal command as a fallback.

**ADB removal (if needed):**
```bash
adb shell dpm remove-active-admin com.example.sleep_less/.SleepLockAdminReceiver
```

After removal, uninstall normally:
```bash
adb uninstall com.example.sleep_less
```

---

## Limitations

### What Sleep Lock can prevent
- ✅ Home button
- ✅ Recents / app switcher
- ✅ Notification shade
- ✅ Quick Settings
- ✅ Status bar interaction
- ✅ App switching
- ✅ Normal uninstall

### What Sleep Lock CANNOT prevent (Android security model)
| Action | Why it cannot be blocked |
|--------|--------------------------|
| Power button → screen off | Hardware interrupt, OS-level |
| Power button → Emergency SOS | Required by law in most regions |
| Recovery mode (Vol Up + Power) | Hardware bootloader, pre-OS |
| Factory reset from recovery | Pre-OS, no app code runs |
| ADB shell from PC | Privileged user access, by design |
| Rooted device bypass | Root supersedes Device Owner |
| OEM emergency modes | Samsung, Xiaomi etc. have OEM overlays |

These limitations exist because Android's security model is designed to prevent **even device management software** from making a device permanently unescapable. This is a deliberate safety mechanism.

---

## Troubleshooting

| Problem | Solution |
|---------|----------|
| "Device Owner not active" banner | Run Step 4 ADB command. Check no accounts on device. |
| Alarm doesn't fire | Check exact alarm permission (Step 6). Check battery optimisation (Step 7). |
| Kiosk exits immediately | Check Device Owner status — without it, Lock Task is only "pinned" mode. |
| App not in foreground after reboot | BootReceiver handles this. Check that `RECEIVE_BOOT_COMPLETED` permission is granted. |
| Status bar still visible | OEM limitation on some devices (Samsung Knox). The API is called but OEM intercepts it. |
