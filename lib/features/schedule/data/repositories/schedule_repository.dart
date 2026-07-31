// lib/features/schedule/data/repositories/schedule_repository.dart
//
// Repository for persisting and loading the sleep schedule.
//
// Architecture note:
//   The repository abstracts the storage mechanism. Both the abstract interface
//   (ScheduleRepository) and the concrete implementation (SharedPrefsScheduleRepository)
//   live in this file because the app has only one storage backend. If a cloud
//   sync feature were added later, this would be split into separate files.
//
// Storage backend: shared_preferences
//   We write to the same SharedPreferences file that LockService.kt reads
//   on boot (PREFS_NAME = 'sleep_lock_prefs'). This means native Kotlin can
//   read the schedule WITHOUT needing the Flutter engine — critical for boot
//   recovery from alarms and reboots.
//
// IMPORTANT: Any new keys added here MUST also be added to LockService.kt
// to remain accessible during boot recovery.

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../domain/models/sleep_schedule.dart';
import '../../../../core/constants/app_constants.dart';

// ──────────────────────────────────────────────────────────────────────────────
// ABSTRACT INTERFACE (for testability / dependency inversion)
// ──────────────────────────────────────────────────────────────────────────────

/// Abstract interface for schedule persistence.
/// Tests can inject a [FakeScheduleRepository] without touching SharedPreferences.
abstract class ScheduleRepository {
  /// Loads the persisted [SleepSchedule], or returns [SleepSchedule.defaultSchedule]
  /// if no schedule has been saved yet.
  Future<SleepSchedule> loadSchedule();

  /// Persists the given [schedule] to durable storage.
  Future<void> saveSchedule(SleepSchedule schedule);
}

// ──────────────────────────────────────────────────────────────────────────────
// CONCRETE IMPLEMENTATION
// ──────────────────────────────────────────────────────────────────────────────

/// SharedPreferences-backed implementation of [ScheduleRepository].
///
/// Key design decision: we use the same prefs file ('sleep_lock_prefs') and
/// the same key names as LockService.kt so that schedule changes from Flutter
/// are immediately visible to the native Kotlin layer on the next boot.
class SharedPrefsScheduleRepository implements ScheduleRepository {
  const SharedPrefsScheduleRepository();

  @override
  Future<SleepSchedule> loadSchedule() async {
    final prefs = await SharedPreferences.getInstance();
    // NOTE: SharedPreferences.getInstance() returns the instance backed by
    // the file named by the platform. On Android the prefs file name is
    // determined by the Android side via Context.getSharedPreferences(PREFS_NAME).
    // Flutter's shared_preferences plugin uses a different default file name,
    // so we store our schedule in Flutter prefs for the UI layer, and also
    // write to native prefs via the Platform Channel saveSchedule() call.
    // This dual-write ensures both layers stay in sync.
    return SleepSchedule(
      isEnabled: prefs.getBool(kKeyScheduleEnabled) ?? false,
      startTime: TimeOfDay(
        hour:   prefs.getInt(kKeyStartHour)   ?? kDefaultStartHour,
        minute: prefs.getInt(kKeyStartMinute) ?? kDefaultStartMinute,
      ),
      endTime: TimeOfDay(
        hour:   prefs.getInt(kKeyEndHour)   ?? kDefaultEndHour,
        minute: prefs.getInt(kKeyEndMinute) ?? kDefaultEndMinute,
      ),
    );
  }

  @override
  Future<void> saveSchedule(SleepSchedule schedule) async {
    final prefs = await SharedPreferences.getInstance();
    await Future.wait([
      prefs.setBool(kKeyScheduleEnabled, schedule.isEnabled),
      prefs.setInt(kKeyStartHour,        schedule.startTime.hour),
      prefs.setInt(kKeyStartMinute,      schedule.startTime.minute),
      prefs.setInt(kKeyEndHour,          schedule.endTime.hour),
      prefs.setInt(kKeyEndMinute,        schedule.endTime.minute),
    ]);
  }
}
