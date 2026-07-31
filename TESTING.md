# Sleep Lock – Testing Guide

## Prerequisites

- Device Owner provisioned (see [SETUP.md](SETUP.md))
- Device connected via ADB
- App installed and running

---

## 1. Unit Tests

```bash
flutter test
```

Tests are located in `test/`. The schedule model and repository logic are unit-testable without a device.

---

## 2. Static Analysis

```bash
flutter analyze
```

Expected: No errors, no warnings.

---

## 3. Build Verification

```bash
# Debug build
flutter build apk --debug

# Release build (requires signing config)
flutter build apk --release
```

---

## 4. Manual Test Cases

### TC-01: Device Owner Verification
**Steps:**
1. Open app
2. Check banner at top of Home screen

**Expected:** Green banner ✅ "Device Owner active — Full kiosk mode enabled"

**If failed:** Run ADB command from SETUP.md Step 4.

---

### TC-02: Schedule Configuration
**Steps:**
1. Tap the bedtime picker → select a time
2. Tap the wake-up picker → select a time
3. Verify duration card updates

**Expected:** Duration shows correct hours/minutes across midnight boundary.

---

### TC-03: Kiosk Mode Activation
**Steps:**
1. Set bedtime to `now + 1 minute`
2. Tap "Enable Sleep Schedule"
3. Wait 1 minute

**Expected:**
- Screen shows lock screen (🌙 Sleep Time)
- Home button does nothing
- Recents button does nothing
- Swipe-down notification shade is blocked
- Status bar disappears (if Device Owner)

---

### TC-04: Emergency Dialer Access
**Steps:**
1. While in kiosk mode
2. Tap "Emergency Call" button

**Expected:** System dialer opens with 112 pre-filled. User can place a call. Pressing back returns to lock screen (NOT to home or another app).

---

### TC-05: Kiosk Mode Deactivation
**Steps:**
1. While in kiosk mode
2. Wait for end time, OR manually deactivate via ADB:
   ```bash
   adb shell am broadcast -a com.sleeplock.app.ACTION_LOCK_END
   ```

**Expected:**
- Lock screen disappears
- Normal Android UI restores (home, recents, status bar)
- App returns to Home screen

---

### TC-06: Boot Recovery – Within Sleep Window
**Steps:**
1. Enable schedule with current time within window
2. Reboot device:
   ```bash
   adb reboot
   ```
3. Wait for device to boot completely

**Expected:**
- Within ~10 seconds of boot: kiosk mode activates
- Lock screen is displayed
- No user interaction required

---

### TC-07: Boot Recovery – Outside Sleep Window
**Steps:**
1. Enable schedule with current time OUTSIDE window
2. Reboot device
3. Wait for device to boot completely

**Expected:**
- Device boots normally
- No kiosk mode activation
- Next alarm is silently rescheduled

---

### TC-08: Escape Hatch – Wrong Text
**Steps:**
1. Open Settings → Remove Sleep Lock
2. Type anything other than the exact phrase
3. Observe button state

**Expected:** "Remove Sleep Lock" button remains disabled (greyed out / opacity 0.4). Nothing happens.

---

### TC-09: Escape Hatch – Paste Prevention
**Steps:**
1. Open Settings → Remove Sleep Lock
2. Copy the confirmation phrase from the quoted display
3. Long-press the text field → Paste

**Expected:** Nothing is pasted. The field remains empty (or unchanged).

---

### TC-10: Escape Hatch – Full Removal Flow
**Steps:**
1. Open Settings → Remove Sleep Lock
2. Type the exact phrase character by character (no paste)
3. Tap "Remove Sleep Lock"
4. In Final Confirmation dialog: tap "Continue"

**Expected:**
- Device Owner cleared
- Success screen shown with ADB removal command
- App can now be uninstalled normally via Settings → Apps

---

### TC-11: Exact Alarm Permission (Android 12+)
**Steps:**
1. Revoke exact alarm permission:
   ```bash
   adb shell appops set com.example.sleep_less SCHEDULE_EXACT_ALARM deny
   ```
2. Open app
3. Try to enable schedule

**Expected:** App shows ⚠ banner with "Grant Alarm Permission" button. Tapping opens Settings → Alarms & Reminders.

---

### TC-12: Schedule Persistence Across App Restart
**Steps:**
1. Set schedule and enable it
2. Force-stop the app:
   ```bash
   adb shell am force-stop com.example.sleep_less
   ```
3. Re-open the app

**Expected:** Schedule times and enabled state are restored from SharedPreferences. Alarm is still pending (AlarmManager survives app force-stop).

---

## 5. ADB Debug Commands

```bash
# Check if Device Owner is set
adb shell dpm list-owners

# Check alarm permission
adb shell appops get com.example.sleep_less SCHEDULE_EXACT_ALARM

# Grant alarm permission
adb shell appops set com.example.sleep_less SCHEDULE_EXACT_ALARM allow

# View app logs
adb logcat -s SleepLockAdmin:I LockService:I BootReceiver:I AlarmReceiver:I MainActivity:I DevicePolicyHelper:I

# Manually trigger lock start
adb shell am start-foreground-service \
  -n com.example.sleep_less/.LockService \
  -a com.sleeplock.app.ACTION_LOCK_START

# Manually trigger lock end
adb shell am broadcast \
  -n com.example.sleep_less/.AlarmReceiver \
  -a com.sleeplock.app.ACTION_LOCK_END

# Check if kiosk mode is active
adb shell am stack list | grep -i lock

# Check foreground services
adb shell dumpsys activity services com.example.sleep_less

# Check pending alarms
adb shell dumpsys alarm | grep sleep_less

# Remove Device Owner (emergency)
adb shell dpm remove-active-admin \
  com.example.sleep_less/.SleepLockAdminReceiver
```

---

## 6. Known Limitations During Testing

| Scenario | Behaviour | Why |
|----------|-----------|-----|
| Power button press | Screen turns off, pressing again shows our lock screen | Hardware interrupt, cannot prevent |
| Long-press power | Power menu shows with "Emergency" option only (in kiosk) | OEM behaviour, system-level |
| ADB `input keyevent KEYCODE_HOME` | Blocked by Lock Task Mode | ✅ Working as intended |
| ADB `input keyevent KEYCODE_BACK` | Blocked by Lock Task Mode | ✅ Working as intended |
| USB debugging while locked | ADB still works | By design — ADB is a privileged escape |
