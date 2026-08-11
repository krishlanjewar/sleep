// lib/core/services/platform_channel_service.dart

import 'package:flutter/services.dart';
import '../constants/app_constants.dart';

class PlatformCallException implements Exception {
  final String method;
  final String message;
  const PlatformCallException(this.method, this.message);

  @override
  String toString() => 'PlatformCallException[$method]: $message';
}

/// The Flutter-side interface to Android's DevicePolicyManager, AlarmManager,
/// ForegroundService, AccessibilityService, and related native APIs.
class PlatformChannelService {
  static const MethodChannel _channel = MethodChannel(kPlatformChannel);

  // ──────────────────────────────────────────────────────────────────────────
  // STATUS & PERMISSIONS
  // ──────────────────────────────────────────────────────────────────────────

  /// Returns true if this app has Device Administrator privileges.
  Future<bool> isDeviceAdminActive() => _invoke<bool>('isDeviceAdminActive');

  /// Requests Device Admin privileges via ACTION_ADD_DEVICE_ADMIN.
  Future<bool> requestDeviceAdmin() => _invoke<bool>('requestDeviceAdmin');

  /// Opens security / device admin settings.
  Future<bool> openDeviceAdminSettings() => _invoke<bool>('openDeviceAdminSettings');

  /// Returns true if exact alarm capability is granted.
  Future<bool> canScheduleExactAlarms() => _invoke<bool>('isExactAlarmAllowed');

  /// Opens settings to request SCHEDULE_EXACT_ALARM.
  Future<void> openExactAlarmSettings() => _invoke<void>('openExactAlarmSettings');

  /// Returns true if AccessibilityService is enabled.
  Future<bool> isAccessibilityServiceEnabled() =>
      _invoke<bool>('isAccessibilityEnabled');

  /// Opens Android Accessibility settings.
  Future<void> openAccessibilitySettings() =>
      _invoke<void>('openAccessibilitySettings');

  // ──────────────────────────────────────────────────────────────────────────
  // LOCK & SCHEDULE CONTROL
  // ──────────────────────────────────────────────────────────────────────────

  /// Calls DevicePolicyManager.lockNow() to lock device immediately.
  Future<bool> lockDevice() => _invoke<bool>('lockDevice');

  /// Saves schedule and schedules exact start and end alarms.
  Future<bool> saveSchedule({
    required int startHour,
    required int startMinute,
    required int endHour,
    required int endMinute,
  }) =>
      _invoke<bool>('saveSchedule', {
        'startHour': startHour,
        'startMinute': startMinute,
        'endHour': endHour,
        'endMinute': endMinute,
      });

  /// Starts Sleep Lock mode manually (Test Mode / Alarm Trigger).
  Future<bool> startSleepLock() => _invoke<bool>('startSleepLock');

  /// Stops Sleep Lock mode and cancels alarms.
  Future<bool> stopSleepLock() => _invoke<bool>('stopSleepLock');

  /// Cancels active schedule alarms.
  Future<bool> cancelSchedule() => _invoke<bool>('cancelSchedule');

  /// Fetches complete native status payload.
  Future<Map<dynamic, dynamic>> getSleepLockStatus() async {
    final result = await _channel.invokeMethod('getSleepLockStatus');
    return (result as Map?) ?? {};
  }

  // ──────────────────────────────────────────────────────────────────────────
  // EMERGENCY
  // ──────────────────────────────────────────────────────────────────────────

  /// Opens system emergency dialer (pre-filled with 112).
  Future<void> openEmergencyDialer() => _invoke<void>('openEmergencyDialer');

  // ──────────────────────────────────────────────────────────────────────────
  // PRIVATE HELPERS
  // ──────────────────────────────────────────────────────────────────────────

  Future<T> _invoke<T>(String method, [dynamic args]) async {
    try {
      final result = await _channel.invokeMethod<T>(method, args);
      if (result == null && T != Null && T.toString() != 'void') {
        if (T == bool) return false as T;
      }
      return result as T;
    } on PlatformException catch (e) {
      throw PlatformCallException(method, e.message ?? e.code);
    }
  }
}
