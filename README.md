# Sleep Lock

> A production-quality Android kiosk app that locks your phone during scheduled sleep hours using Android Device Owner (Enterprise) APIs.

---

## What it does

Sleep Lock turns your Android phone into a **dedicated kiosk device** during your configured sleep window. During this time:

- The phone displays only the Sleep Lock screen (🌙 Sleep Time, current time, unlock time)
- The home button is blocked
- Recents/app switcher is blocked
- Notification shade and Quick Settings are disabled
- Only the Emergency Dialer is accessible
- The screen stays on
- The lock survives device reboot

When the sleep window ends, everything restores automatically.

---

## Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                     Flutter Layer                           │
│  ┌──────────────┐  ┌─────────────────┐  ┌───────────────┐  │
│  │  HomeScreen  │  │   LockScreen    │  │  RemoveScreen │  │
│  │  (schedule)  │  │  (kiosk UI)     │  │  (escape hatch│  │
│  └──────┬───────┘  └────────┬────────┘  └───────┬───────┘  │
│         │                   │                    │          │
│  ┌──────▼───────────────────▼────────────────────▼───────┐  │
│  │              ScheduleProvider (ChangeNotifier)        │  │
│  └──────┬──────────────────────────────┬────────────────┘  │
│         │                              │                    │
│  ┌──────▼──────────┐    ┌─────────────▼──────────────────┐  │
│  │ ScheduleRepo    │    │  PlatformChannelService         │  │
│  │ (SharedPrefs)   │    │  (MethodChannel bridge)         │  │
│  └─────────────────┘    └──────────────┬─────────────────┘  │
└─────────────────────────────────────────┼────────────────────┘
                          Platform Channel │ com.sleeplock.app/device_policy
┌─────────────────────────────────────────▼────────────────────┐
│                     Kotlin / Android Layer                    │
│  ┌──────────────┐  ┌──────────────────┐  ┌────────────────┐  │
│  │ MainActivity │  │ DevicePolicyHelper│  │ LockService    │  │
│  │ (Channel host│  │ (DPM wrapper)     │  │ (Foreground)   │  │
│  └──────────────┘  └──────────────────┘  └───────┬────────┘  │
│  ┌──────────────┐  ┌──────────────────┐          │           │
│  │ BootReceiver │  │  AlarmReceiver   │◄─────────┘           │
│  │ (boot event) │  │  (exact alarms)  │  AlarmManager        │
│  └──────────────┘  └──────────────────┘                      │
│  ┌──────────────────────────────────────────────────────────┐ │
│  │           SleepLockAdminReceiver (DeviceAdminReceiver)   │ │
│  └──────────────────────────────────────────────────────────┘ │
└───────────────────────────────────────────────────────────────┘
```

---

## File Structure

```
sleep_less/
├── lib/
│   ├── main.dart                          # Composition root
│   ├── core/
│   │   ├── constants/app_constants.dart   # All constants
│   │   ├── theme/app_theme.dart           # Material 3 dark theme
│   │   ├── extensions/time_of_day_extension.dart
│   │   └── services/platform_channel_service.dart  # Flutter↔Kotlin bridge
│   └── features/
│       ├── schedule/
│       │   ├── domain/models/sleep_schedule.dart   # Domain model
│       │   ├── data/repositories/schedule_repository.dart
│       │   └── presentation/
│       │       ├── providers/schedule_provider.dart # ViewModel
│       │       ├── screens/home_screen.dart         # Config UI
│       │       └── screens/remove_screen.dart       # Escape hatch
│       └── lock/
│           └── presentation/screens/lock_screen.dart  # Kiosk UI
│
└── android/app/src/main/
    ├── AndroidManifest.xml
    ├── kotlin/com/example/sleep_less/
    │   ├── MainActivity.kt                # Channel host + kiosk controller
    │   ├── SleepLockAdminReceiver.kt      # DeviceAdminReceiver
    │   ├── DevicePolicyHelper.kt          # DPM singleton wrapper
    │   ├── LockService.kt                 # Foreground service
    │   ├── BootReceiver.kt                # Boot recovery
    │   └── AlarmReceiver.kt               # Exact alarm handler
    └── res/xml/device_admin.xml           # Device admin policy
```

---

## Technology Stack

| Layer | Technology |
|-------|-----------|
| UI | Flutter + Material 3 |
| Language | Dart 3 + Kotlin |
| State Management | ChangeNotifier |
| Persistence | SharedPreferences |
| Native Bridge | Platform Channels (MethodChannel) |
| Scheduling | AlarmManager (exact alarms) |
| Kiosk | Lock Task Mode (Device Owner) |
| Boot Recovery | BroadcastReceiver + AlarmManager |
| Background | Foreground Service |

---

## Quick Start

1. **Read [SETUP.md](SETUP.md)** for Device Owner provisioning.
2. **Build & install:** `flutter run`
3. **Set Device Owner via ADB:**
   ```bash
   adb shell dpm set-device-owner com.example.sleep_less/.SleepLockAdminReceiver
   ```
4. Open the app, set your schedule, and tap **Enable Sleep Schedule**.

---

## Platform Channel API

| Method | Direction | Returns | Description |
|--------|-----------|---------|-------------|
| `isDeviceOwner` | Flutter→Native | `bool` | Is this app Device Owner? |
| `isDeviceAdmin` | Flutter→Native | `bool` | Is Device Admin active? |
| `isKioskActive` | Flutter→Native | `bool` | Is kiosk mode currently on? |
| `startKiosk` | Flutter→Native | `bool` | Activate Lock Task Mode |
| `stopKiosk` | Flutter→Native | `bool` | Deactivate Lock Task Mode |
| `saveSchedule` | Flutter→Native | `bool` | Persist schedule to native prefs |
| `startAlarmSchedule` | Flutter→Native | `bool` | Enable schedule + set alarm |
| `cancelAlarmSchedule` | Flutter→Native | `bool` | Disable schedule + cancel alarms |
| `openEmergencyDialer` | Flutter→Native | `void` | Open system dialer |
| `openExactAlarmSettings` | Flutter→Native | `void` | Open alarm settings page |
| `clearDeviceOwner` | Flutter→Native | `bool` | Remove Device Owner (irreversible) |
| `canScheduleExactAlarms` | Flutter→Native | `bool` | Check alarm permission |
| `onKioskStateChanged` | Native→Flutter | `void` | Push kiosk state change |

---

## Key Android APIs Used

- `DevicePolicyManager.setLockTaskPackages()` — whitelist packages for kiosk
- `DevicePolicyManager.setLockTaskFeatures()` — disable home/recents/notifications
- `DevicePolicyManager.setStatusBarDisabled()` — hide notification shade
- `Activity.startLockTask()` — enter Lock Task Mode (full kiosk with Device Owner)
- `AlarmManager.setExactAndAllowWhileIdle()` — fire alarms in Doze mode
- `PowerManager.FULL_WAKE_LOCK` — keep screen on during sleep lock
- `DeviceAdminReceiver` — Device Owner binding point

---

## Security Model

Sleep Lock relies on Android's Device Owner model, not root or hidden APIs.

**What this means:**
- Fully compliant with Android Enterprise
- Works on stock Android (no modifications required)
- Cannot be permanently locked (recovery mode and ADB always provide an escape)
- Designed for **personal discipline**, not for restricting others

---

## License

Personal use only. Not for distribution.
