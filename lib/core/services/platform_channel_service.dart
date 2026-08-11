// lib/core/services/platform_channel_service.dart
//
// The single Flutter-side bridge to the native Kotlin layer.
//
// Architecture decision: All platform channel calls go through this service.
// No other Dart file should import `flutter/services.dart` and call
// MethodChannel directly. This pattern:
//   - Makes mocking trivial in tests (swap implementation)
//   - Centralises error handling and logging
//   - Prevents channel name strings from scattering across the codebase

import 'package:flutter/services.dart';
import '../constants/app_constants.dart';

/// Thrown when a native platform call fails unexpectedly.
class PlatformCallException implements Exception {
  final String method;
  final String message;
  const PlatformCallException(this.method, this.message);

  @override
  String toString() => 'PlatformCallException[$method]: $message';
}

/// The Flutter-side interface to Android's DevicePolicyManager, AlarmManager,
/// LockService, and related native APIs.
///
/// Usage:
///   final service = PlatformChannelService();
///   final isOwner = await service.isDeviceOwner();
class PlatformChannelService {
  static const MethodChannel _channel = MethodChannel(kPlatformChannel);

  // ──────────────────────────────────────────────────────────────────────────
  // STATUS
  // ──────────────────────────────────────────────────────────────────────────

  /// Returns true if this app is the Android Device Owner.
  /// Full kiosk mode requires Device Owner; without it, only pinned mode works.
  Future<bool> isDeviceOwner() => _invoke<bool>('isDeviceOwner');

  /// Returns true if this app has Device Admin privileges (weaker than Device Owner).
  Future<bool> isDeviceAdmin() => _invoke<bool>('isDeviceAdmin');

  /// Returns true if kiosk mode is currently active.
  Future<bool> isKioskActive() => _invoke<bool>('isKioskActive');

  /// Returns true if this app can schedule exact alarms.
  /// On Android 12+, user must grant SCHEDULE_EXACT_ALARM in Settings.
  Future<bool> canScheduleExactAlarms() => _invoke<bool>('canScheduleExactAlarms');

  // ──────────────────────────────────────────────────────────────────────────
  // KIOSK CONTROL
  // ──────────────────────────────────────────────────────────────────────────

  /// Activates kiosk mode immediately (Lock Task Mode via Device Owner).
  /// Returns true if startLockTask() was called successfully.
  Future<bool> startKiosk() => _invoke<bool>('startKiosk');

  /// Deactivates kiosk mode and restores normal Android UI.
  Future<bool> stopKiosk() => _invoke<bool>('stopKiosk');

  // ──────────────────────────────────────────────────────────────────────────
  // SCHEDULE MANAGEMENT
  // ──────────────────────────────────────────────────────────────────────────

  /// Persists the sleep schedule to SharedPreferences (accessible by Kotlin
  /// without the Flutter engine for boot recovery).
  Future<bool> saveSchedule({
    required int startHour,
    required int startMinute,
    required int endHour,
    required int endMinute,
  }) =>
      _invoke<bool>('saveSchedule', {
        'startHour':   startHour,
        'startMinute': startMinute,
        'endHour':     endHour,
        'endMinute':   endMinute,
      });

  /// Enables the schedule and schedules the next exact alarm.
  Future<bool> startAlarmSchedule() => _invoke<bool>('startAlarmSchedule');

  /// Disables the schedule and cancels all pending alarms.
  Future<bool> cancelAlarmSchedule() => _invoke<bool>('cancelAlarmSchedule');

  // ──────────────────────────────────────────────────────────────────────────
  // PERMISSIONS & SETTINGS
  // ──────────────────────────────────────────────────────────────────────────

  /// Opens the Android Settings page for granting SCHEDULE_EXACT_ALARM.
  /// Only relevant on Android 12+ (API 31+).
  Future<void> openExactAlarmSettings() => _invoke<void>('openExactAlarmSettings');

  // ──────────────────────────────────────────────────────────────────────────
  // EMERGENCY
  // ──────────────────────────────────────────────────────────────────────────

  /// Opens the system emergency dialer (pre-filled with 112).
  /// The dialer is whitelisted as a lock task package, so it works in kiosk.
  Future<void> openEmergencyDialer() => _invoke<void>('openEmergencyDialer');

  // ──────────────────────────────────────────────────────────────────────────
  // DEVICE OWNER REMOVAL
  // ──────────────────────────────────────────────────────────────────────────

  /// Clears Device Owner status permanently.
  ///
  /// IMPORTANT: After calling this:
  ///   - All kiosk/Device Owner privileges are gone immediately
  ///   - The app can be uninstalled normally
  ///   - This CANNOT be undone without re-running ADB provisioning
  ///
  /// Only call after the full escape hatch confirmation flow.
  Future<bool> clearDeviceOwner() => _invoke<bool>('clearDeviceOwner');

  // ──────────────────────────────────────────────────────────────────────────
  // ACCESSIBILITY SERVICE
  // ──────────────────────────────────────────────────────────────────────────

  /// Returns true if SleepLockAccessibilityService is enabled by the user
  /// in Settings → Accessibility → Sleep Lock Protection.
  ///
  /// When enabled, the service blocks the "Stop pinning?" escape dialog,
  /// making pinned mode nearly as strong as Device Owner kiosk.
  Future<bool> isAccessibilityServiceEnabled() =>
      _invoke<bool>('isAccessibilityServiceEnabled');

  /// Opens Android Settings → Accessibility so the user can enable
  /// Sleep Lock Protection (SleepLockAccessibilityService).
  Future<void> openAccessibilitySettings() =>
      _invoke<void>('openAccessibilitySettings');

  // ──────────────────────────────────────────────────────────────────────────
  // KIOSK STATE CALLBACK (Native → Flutter)
  // ──────────────────────────────────────────────────────────────────────────

  /// Registers a callback for native-initiated kiosk state changes
  /// (e.g., alarm fires while app is in background or after boot).
  void setKioskStateListener(void Function(bool isLocked) onStateChange) {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onKioskStateChanged') {
        final args = call.arguments as Map?;
        final isLocked = args?['isLocked'] as bool? ?? false;
        onStateChange(isLocked);
      }
    });
  }

  // ──────────────────────────────────────────────────────────────────────────
  // PRIVATE HELPERS
  // ──────────────────────────────────────────────────────────────────────────

  /// Generic invoker that handles null coercion and PlatformException mapping.
  Future<T> _invoke<T>(String method, [dynamic args]) async {
    try {
      final result = await _channel.invokeMethod<T>(method, args);
      // invokeMethod returns null for void methods; T=void is fine.
      if (result == null && T != Null && T.toString() != 'void') {
        // For bool methods, default to false on null (defensive)
        if (T == bool) return false as T;
      }
      return result as T;
    } on PlatformException catch (e) {
      throw PlatformCallException(method, e.message ?? e.code);
    }
  }
}
