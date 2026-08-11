// lib/features/sleep_lock/domain/models/sleep_lock_state.dart

enum SleepLockStatusState {
  normal,
  sleepPending,
  sleepActive,
  deviceLocked,
  userUnlockedDuringSleep,
  sleepFinished,
  deviceAdminMissing,
  error,
}

class SleepLockStateData {
  final SleepLockStatusState state;
  final bool isDeviceAdminActive;
  final bool isExactAlarmAllowed;
  final bool isAccessibilityEnabled;
  final bool isSleepActive;
  final int startHour;
  final int startMinute;
  final int endHour;
  final int endMinute;
  final String? errorMessage;

  const SleepLockStateData({
    this.state = SleepLockStatusState.normal,
    this.isDeviceAdminActive = false,
    this.isExactAlarmAllowed = false,
    this.isAccessibilityEnabled = false,
    this.isSleepActive = false,
    this.startHour = 22,
    this.startMinute = 30,
    this.endHour = 0,
    this.endMinute = 30,
    this.errorMessage,
  });

  SleepLockStateData copyWith({
    SleepLockStatusState? state,
    bool? isDeviceAdminActive,
    bool? isExactAlarmAllowed,
    bool? isAccessibilityEnabled,
    bool? isSleepActive,
    int? startHour,
    int? startMinute,
    int? endHour,
    int? endMinute,
    String? errorMessage,
  }) {
    return SleepLockStateData(
      state: state ?? this.state,
      isDeviceAdminActive: isDeviceAdminActive ?? this.isDeviceAdminActive,
      isExactAlarmAllowed: isExactAlarmAllowed ?? this.isExactAlarmAllowed,
      isAccessibilityEnabled: isAccessibilityEnabled ?? this.isAccessibilityEnabled,
      isSleepActive: isSleepActive ?? this.isSleepActive,
      startHour: startHour ?? this.startHour,
      startMinute: startMinute ?? this.startMinute,
      endHour: endHour ?? this.endHour,
      endMinute: endMinute ?? this.endMinute,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }
}
