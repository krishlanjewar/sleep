// lib/features/schedule/domain/models/sleep_schedule.dart
//
// The core domain model for a sleep schedule.
//
// We use a plain immutable class (no code generation) since the model is
// tiny (4 integers + 1 bool) and keeping it dependency-free in the domain
// layer is cleaner than pulling in freezed for something this simple.

import 'package:flutter/material.dart';

/// Represents a configured sleep schedule.
///
/// A [SleepSchedule] is immutable. To change it, call [copyWith].
/// Serialisation is handled at the repository layer (SharedPreferences).
class SleepSchedule {
  /// Whether the schedule is currently active (alarms registered).
  final bool isEnabled;

  /// The time at which the kiosk lock activates.
  final TimeOfDay startTime;

  /// The time at which the kiosk lock deactivates.
  final TimeOfDay endTime;

  const SleepSchedule({
    required this.isEnabled,
    required this.startTime,
    required this.endTime,
  });

  /// The default schedule: 10:30 PM → 6:00 AM, disabled.
  factory SleepSchedule.defaultSchedule() => const SleepSchedule(
    isEnabled: false,
    startTime: TimeOfDay(hour: 22, minute: 30),
    endTime:   TimeOfDay(hour: 0,  minute: 30),
  );


  /// Creates a copy of this schedule with selected fields overridden.
  SleepSchedule copyWith({
    bool?      isEnabled,
    TimeOfDay? startTime,
    TimeOfDay? endTime,
  }) =>
      SleepSchedule(
        isEnabled: isEnabled ?? this.isEnabled,
        startTime: startTime ?? this.startTime,
        endTime:   endTime   ?? this.endTime,
      );

  /// Returns the duration of the sleep window as a [Duration].
  /// Correctly handles overnight windows (e.g. 22:30 → 06:00 = 7h30m).
  Duration get sleepDuration {
    var startMinutes = startTime.hour * 60 + startTime.minute;
    var endMinutes   = endTime.hour   * 60 + endTime.minute;
    if (endMinutes <= startMinutes) {
      endMinutes += 24 * 60; // next day
    }
    return Duration(minutes: endMinutes - startMinutes);
  }

  /// Human-readable duration string like "7h 30m".
  String get durationString {
    final d = sleepDuration;
    final hours   = d.inHours;
    final minutes = d.inMinutes.remainder(60);
    if (minutes == 0) return '${hours}h';
    return '${hours}h ${minutes}m';
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SleepSchedule &&
          other.isEnabled  == isEnabled  &&
          other.startTime  == startTime  &&
          other.endTime    == endTime;

  @override
  int get hashCode => Object.hash(isEnabled, startTime, endTime);

  @override
  String toString() =>
      'SleepSchedule(enabled=$isEnabled, '
      '${startTime.hour}:${startTime.minute} → '
      '${endTime.hour}:${endTime.minute})';
}
