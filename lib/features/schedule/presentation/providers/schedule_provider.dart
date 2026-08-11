// lib/features/schedule/presentation/providers/schedule_provider.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/models/sleep_schedule.dart';
import '../../data/repositories/schedule_repository.dart';
import '../../../../core/services/platform_channel_service.dart';
import '../../../sleep_lock/domain/models/sleep_lock_state.dart';

final scheduleRepositoryProvider = Provider<ScheduleRepository>((ref) {
  return const SharedPrefsScheduleRepository();
});

final platformChannelServiceProvider = Provider<PlatformChannelService>((ref) {
  return PlatformChannelService();
});

final scheduleProvider =
    StateNotifierProvider<ScheduleNotifier, SleepLockStateData>((ref) {
  return ScheduleNotifier(
    repository: ref.watch(scheduleRepositoryProvider),
    platform: ref.watch(platformChannelServiceProvider),
  );
});

class ScheduleNotifier extends StateNotifier<SleepLockStateData> {
  final ScheduleRepository _repository;
  final PlatformChannelService _platform;

  ScheduleNotifier({
    required ScheduleRepository repository,
    required PlatformChannelService platform,
  })  : _repository = repository, // ignore: prefer_initializing_formals
        _platform = platform,     // ignore: prefer_initializing_formals
        super(const SleepLockStateData()) {
    initialize();
  }



  PlatformChannelService get platform => _platform;

  Future<void> initialize() async {
    try {
      final schedule = await _repository.loadSchedule();
      final statusMap = await _platform.getSleepLockStatus();

      final isAdmin = statusMap['isDeviceAdminActive'] as bool? ?? false;
      final canAlarm = statusMap['isExactAlarmAllowed'] as bool? ?? false;
      final isAccess = statusMap['isAccessibilityEnabled'] as bool? ?? false;
      final isSleep = statusMap['isSleepActive'] as bool? ?? false;
      final stateStr = statusMap['sleepState'] as String? ?? 'NORMAL';

      SleepLockStatusState stateEnum = _mapStateEnum(stateStr, isAdmin, isSleep);

      state = state.copyWith(
        state: stateEnum,
        isDeviceAdminActive: isAdmin,
        isExactAlarmAllowed: canAlarm,
        isAccessibilityEnabled: isAccess,
        isSleepActive: isSleep,
        startHour: schedule.startTime.hour,
        startMinute: schedule.startTime.minute,
        endHour: schedule.endTime.hour,
        endMinute: schedule.endTime.minute,
      );
    } catch (e) {
      state = state.copyWith(
        state: SleepLockStatusState.error,
        errorMessage: 'Failed to initialize: $e',
      );
    }
  }

  Future<void> refreshPermissions() async {
    try {
      final statusMap = await _platform.getSleepLockStatus();
      final isAdmin = statusMap['isDeviceAdminActive'] as bool? ?? false;
      final canAlarm = statusMap['isExactAlarmAllowed'] as bool? ?? false;
      final isAccess = statusMap['isAccessibilityEnabled'] as bool? ?? false;

      state = state.copyWith(
        isDeviceAdminActive: isAdmin,
        isExactAlarmAllowed: canAlarm,
        isAccessibilityEnabled: isAccess,
      );
    } catch (e) {
      state = state.copyWith(errorMessage: 'Failed to refresh permissions: $e');
    }
  }

  Future<void> requestDeviceAdmin() async {
    try {
      await _platform.requestDeviceAdmin();
      await refreshPermissions();
    } catch (e) {
      state = state.copyWith(errorMessage: 'Failed to request Device Admin: $e');
    }
  }

  Future<void> openExactAlarmSettings() async {
    await _platform.openExactAlarmSettings();
  }

  Future<void> openAccessibilitySettings() async {
    await _platform.openAccessibilitySettings();
  }

  Future<void> updateSchedule(TimeOfDay start, TimeOfDay end) async {
    try {
      final schedule = SleepSchedule(
        isEnabled: true,
        startTime: start,
        endTime: end,
      );
      await _repository.saveSchedule(schedule);
      await _platform.saveSchedule(
        startHour: start.hour,
        startMinute: start.minute,
        endHour: end.hour,
        endMinute: end.minute,
      );

      state = state.copyWith(
        startHour: start.hour,
        startMinute: start.minute,
        endHour: end.hour,
        endMinute: end.minute,
        state: SleepLockStatusState.sleepPending,
      );
    } catch (e) {
      state = state.copyWith(errorMessage: 'Failed to save schedule: $e');
    }
  }

  Future<bool> lockNowTest() async {
    try {
      if (!state.isDeviceAdminActive) {
        state = state.copyWith(
          state: SleepLockStatusState.deviceAdminMissing,
          errorMessage: 'Device Administrator is required to lock screen.',
        );
        return false;
      }
      return await _platform.lockDevice();
    } catch (e) {
      state = state.copyWith(errorMessage: 'Test lock failed: $e');
      return false;
    }
  }

  Future<void> startSleepLockTest() async {
    try {
      final locked = await _platform.startSleepLock();
      state = state.copyWith(
        isSleepActive: true,
        state: locked ? SleepLockStatusState.deviceLocked : SleepLockStatusState.userUnlockedDuringSleep,
      );
    } catch (e) {
      state = state.copyWith(errorMessage: 'Test sleep lock failed: $e');
    }
  }

  Future<void> stopSleepLock() async {
    try {
      await _platform.stopSleepLock();
      state = state.copyWith(
        isSleepActive: false,
        state: SleepLockStatusState.normal,
      );
    } catch (e) {
      state = state.copyWith(errorMessage: 'Failed to stop sleep lock: $e');
    }
  }

  SleepLockStatusState _mapStateEnum(String stateStr, bool isAdmin, bool isSleep) {
    if (!isAdmin) return SleepLockStatusState.deviceAdminMissing;
    if (isSleep) return SleepLockStatusState.userUnlockedDuringSleep;
    switch (stateStr) {
      case 'SLEEP_ACTIVE':
        return SleepLockStatusState.sleepActive;
      case 'DEVICE_LOCKED':
        return SleepLockStatusState.deviceLocked;
      case 'USER_UNLOCKED_DURING_SLEEP':
        return SleepLockStatusState.userUnlockedDuringSleep;
      case 'SLEEP_FINISHED':
        return SleepLockStatusState.sleepFinished;
      default:
        return SleepLockStatusState.normal;
    }
  }
}
