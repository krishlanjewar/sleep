// lib/features/schedule/presentation/providers/schedule_provider.dart
//
// ChangeNotifier-based state management for the schedule feature.
//
// Architecture note:
//   We use ChangeNotifier (instead of Riverpod or Bloc) because:
//   1. The state is local to one feature with minimal complexity.
//   2. No Riverpod code generation is set up in this project.
//   3. ChangeNotifier + Provider (built into Flutter via InheritedWidget)
//      is zero-dependency and boot-reliable.
//   If the project scales, migrate to AsyncNotifierProvider with Riverpod.

import 'package:flutter/material.dart';
import '../../domain/models/sleep_schedule.dart';
import '../../data/repositories/schedule_repository.dart';
import '../../../../core/services/platform_channel_service.dart';

/// The possible states of the kiosk / schedule system.
enum SleepLockStatus {
  /// Initial load not yet completed.
  loading,

  /// System loaded, Device Owner NOT active (limited kiosk ability).
  notDeviceOwner,

  /// Schedule disabled, Device Owner active, ready to activate.
  idle,

  /// Schedule enabled, alarms set, waiting for sleep window.
  scheduled,

  /// Currently within sleep window — kiosk is ACTIVE.
  locked,

  /// An error occurred during the last operation.
  error,
}

/// State object for the schedule screen.
class ScheduleState {
  final SleepLockStatus status;
  final SleepSchedule   schedule;
  final bool            isDeviceOwner;
  final bool            canScheduleExactAlarms;
  final bool            isAccessibilityEnabled;
  final String?         errorMessage;

  const ScheduleState({
    required this.status,
    required this.schedule,
    required this.isDeviceOwner,
    required this.canScheduleExactAlarms,
    this.isAccessibilityEnabled = false,
    this.errorMessage,
  });

  ScheduleState copyWith({
    SleepLockStatus?  status,
    SleepSchedule?    schedule,
    bool?             isDeviceOwner,
    bool?             canScheduleExactAlarms,
    bool?             isAccessibilityEnabled,
    String?           errorMessage,
  }) =>
      ScheduleState(
        status:                 status                ?? this.status,
        schedule:               schedule              ?? this.schedule,
        isDeviceOwner:          isDeviceOwner         ?? this.isDeviceOwner,
        canScheduleExactAlarms: canScheduleExactAlarms ?? this.canScheduleExactAlarms,
        isAccessibilityEnabled: isAccessibilityEnabled ?? this.isAccessibilityEnabled,
        errorMessage:           errorMessage,
      );

  factory ScheduleState.initial() => ScheduleState(
    status:                 SleepLockStatus.loading,
    schedule:               SleepSchedule.defaultSchedule(),
    isDeviceOwner:          false,
    canScheduleExactAlarms: false,
    isAccessibilityEnabled: false,
  );
}

/// ViewModel / Controller for the schedule feature.
///
/// Responsibilities:
///   - Load schedule from repository on startup.
///   - Check native status (Device Owner, kiosk active, exact alarm permission).
///   - Enable/disable the schedule, coordinating with PlatformChannelService.
///   - Receive native-initiated kiosk state changes (alarm fires, boot).
///   - Keep [ScheduleState] up to date and notify listeners.
class ScheduleProvider extends ChangeNotifier {
  final ScheduleRepository    _repository;
  final PlatformChannelService _platform;

  /// Exposed for use in RemoveScreen's Device Owner clearance flow.
  PlatformChannelService get platform => _platform;

  ScheduleState _state = ScheduleState.initial();
  ScheduleState get state => _state;

  ScheduleProvider({
    required ScheduleRepository    repository,
    required PlatformChannelService platform,
  })  : _repository = repository, // ignore: prefer_initializing_formals
        _platform   = platform {  // ignore: prefer_initializing_formals
    // Register listener for native-initiated kiosk state changes
    // (e.g., alarm fires while app is in background)
    _platform.setKioskStateListener(_onNativeKioskStateChanged);
  }

  // ──────────────────────────────────────────────────────────────────────────
  // INITIALISATION
  // ──────────────────────────────────────────────────────────────────────────

  /// Loads all initial state. Call from the first screen's initState.
  Future<void> initialize() async {
    try {
      final results = await Future.wait([
        _repository.loadSchedule(),
        _platform.isDeviceOwner(),
        _platform.isKioskActive(),
        _platform.canScheduleExactAlarms(),
        _platform.isAccessibilityServiceEnabled(),
      ]);

      final schedule               = results[0] as SleepSchedule;
      final isOwner                = results[1] as bool;
      final isKioskActive          = results[2] as bool;
      final canScheduleExactAlarms = results[3] as bool;
      final isAccessibility        = results[4] as bool;

      SleepLockStatus status;
      if (isKioskActive) {
        status = SleepLockStatus.locked;
      } else if (!isOwner) {
        status = SleepLockStatus.notDeviceOwner;
      } else if (schedule.isEnabled) {
        status = SleepLockStatus.scheduled;
      } else {
        status = SleepLockStatus.idle;
      }

      _state = ScheduleState(
        status:                 status,
        schedule:               schedule,
        isDeviceOwner:          isOwner,
        canScheduleExactAlarms: canScheduleExactAlarms,
        isAccessibilityEnabled: isAccessibility,
      );
      notifyListeners();
    } catch (e) {
      _setError('Failed to initialise: $e');
    }
  }

  // ──────────────────────────────────────────────────────────────────────────
  // SCHEDULE MUTATION
  // ──────────────────────────────────────────────────────────────────────────

  /// Updates the start time, persists, and re-syncs with native layer.
  Future<void> setStartTime(TimeOfDay time) async {
    final updated = _state.schedule.copyWith(startTime: time);
    await _persistAndSync(updated);
  }

  /// Updates the end time, persists, and re-syncs with native layer.
  Future<void> setEndTime(TimeOfDay time) async {
    final updated = _state.schedule.copyWith(endTime: time);
    await _persistAndSync(updated);
  }

  // ──────────────────────────────────────────────────────────────────────────
  // ENABLE / DISABLE
  // ──────────────────────────────────────────────────────────────────────────

  /// Enables the sleep schedule:
  ///   1. Saves schedule times to SharedPreferences (Flutter & native).
  ///   2. Calls startAlarmSchedule() to register the next exact alarm.
  ///   3. Updates state to [SleepLockStatus.scheduled].
  Future<void> enableSchedule() async {
    try {
      final canAlarm = await _platform.canScheduleExactAlarms();
      if (!canAlarm) {
        _state = _state.copyWith(
          canScheduleExactAlarms: false,
          errorMessage: 'Please grant exact alarm permission first.',
        );
        notifyListeners();
        return;
      }

      final updated = _state.schedule.copyWith(isEnabled: true);
      await _persistAndSync(updated);
      await _platform.startAlarmSchedule();

      _state = _state.copyWith(
        status:   SleepLockStatus.scheduled,
        schedule: updated,
      );
      notifyListeners();
    } catch (e) {
      _setError('Failed to enable schedule: $e');
    }
  }

  /// Disables the sleep schedule:
  ///   1. Cancels all pending alarms.
  ///   2. If kiosk is active, deactivates it.
  ///   3. Updates state to [SleepLockStatus.idle].
  Future<void> disableSchedule() async {
    try {
      await _platform.cancelAlarmSchedule();

      if (_state.status == SleepLockStatus.locked) {
        await _platform.stopKiosk();
      }

      final updated = _state.schedule.copyWith(isEnabled: false);
      await _persistAndSync(updated);

      _state = _state.copyWith(
        status:   SleepLockStatus.idle,
        schedule: updated,
      );
      notifyListeners();
    } catch (e) {
      _setError('Failed to disable schedule: $e');
    }
  }

  // ──────────────────────────────────────────────────────────────────────────
  // IMMEDIATE KIOSK CONTROL (for testing / manual activation)
  // ──────────────────────────────────────────────────────────────────────────

  /// Activates kiosk mode immediately, bypassing the alarm schedule.
  ///
  /// Useful for:
  ///   - Testing that Lock Task Mode works before the scheduled time.
  ///   - Manually locking the device ahead of the sleep window.
  ///
  /// The native side calls startLockTask() on the MainActivity, which (with
  /// Device Owner) enters full kiosk mode. Without Device Owner, this enters
  /// "pinned" mode only (escapable via long-press Back+Recents).
  Future<void> activateKioskNow() async {
    try {
      final success = await _platform.startKiosk();
      if (success) {
        _state = _state.copyWith(status: SleepLockStatus.locked);
        notifyListeners();
      } else {
        _setError('Failed to start kiosk — is Device Owner active?');
      }
    } catch (e) {
      _setError('Kiosk activation error: $e');
    }
  }

  /// Deactivates kiosk mode immediately.
  /// Use this to exit a test kiosk session before the schedule end time.
  Future<void> deactivateKioskNow() async {
    try {
      await _platform.stopKiosk();
      _state = _state.copyWith(
        status: _state.schedule.isEnabled
            ? SleepLockStatus.scheduled
            : SleepLockStatus.idle,
      );
      notifyListeners();
    } catch (e) {
      _setError('Kiosk deactivation error: $e');
    }
  }

  // ──────────────────────────────────────────────────────────────────────────
  // EXACT ALARM PERMISSION
  // ──────────────────────────────────────────────────────────────────────────

  /// Opens Android Settings for the user to grant SCHEDULE_EXACT_ALARM.
  Future<void> openExactAlarmSettings() async {
    await _platform.openExactAlarmSettings();
  }

  /// Re-checks exact alarm permission (call after returning from Settings).
  Future<void> recheckExactAlarmPermission() async {
    final canAlarm = await _platform.canScheduleExactAlarms();
    _state = _state.copyWith(canScheduleExactAlarms: canAlarm);
    notifyListeners();
  }

  /// Re-checks whether the Accessibility Service is enabled.
  /// Call this when the app resumes from the Accessibility Settings page.
  Future<void> checkAccessibilityEnabled() async {
    final enabled = await _platform.isAccessibilityServiceEnabled();
    _state = _state.copyWith(isAccessibilityEnabled: enabled);
    notifyListeners();
  }

  /// Opens Android Settings → Accessibility so the user can enable
  /// the Sleep Lock Protection accessibility service.
  Future<void> openAccessibilitySettings() async {
    await _platform.openAccessibilitySettings();
  }

  // ──────────────────────────────────────────────────────────────────────────
  // NATIVE CALLBACK
  // ──────────────────────────────────────────────────────────────────────────

  /// Called by [PlatformChannelService] when the native layer changes kiosk state.
  /// E.g., AlarmReceiver fires at 10:30 PM and LockService activates kiosk.
  void _onNativeKioskStateChanged(bool isLocked) {
    _state = _state.copyWith(
      status: isLocked ? SleepLockStatus.locked : SleepLockStatus.scheduled,
    );
    notifyListeners();
  }

  // ──────────────────────────────────────────────────────────────────────────
  // PRIVATE HELPERS
  // ──────────────────────────────────────────────────────────────────────────

  /// Persists [schedule] to both Flutter SharedPreferences and native Kotlin prefs.
  Future<void> _persistAndSync(SleepSchedule schedule) async {
    await _repository.saveSchedule(schedule);
    await _platform.saveSchedule(
      startHour:   schedule.startTime.hour,
      startMinute: schedule.startTime.minute,
      endHour:     schedule.endTime.hour,
      endMinute:   schedule.endTime.minute,
    );
  }

  void _setError(String message) {
    _state = _state.copyWith(
      status:       SleepLockStatus.error,
      errorMessage: message,
    );
    notifyListeners();
  }
}
