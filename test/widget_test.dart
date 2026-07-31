// test/widget_test.dart
//
// Basic smoke test for the Sleep Lock app.
// Full feature tests require Device Owner (only testable on a physical device).
// This test verifies the app bootstraps without crashing.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// We test the domain model in isolation — no platform channels required.
import 'package:sleep_less/features/schedule/domain/models/sleep_schedule.dart';

void main() {
  group('SleepSchedule domain model', () {
    test('defaultSchedule returns 10:30 PM → 6:00 AM', () {
      final schedule = SleepSchedule.defaultSchedule();
      expect(schedule.isEnabled, isFalse);
      expect(schedule.startTime.hour,   22);
      expect(schedule.startTime.minute, 30);
      expect(schedule.endTime.hour,     6);
      expect(schedule.endTime.minute,   0);
    });

    test('sleepDuration calculates overnight window correctly', () {
      final schedule = SleepSchedule.defaultSchedule();
      // 22:30 → 06:00 = 7.5 hours = 450 minutes
      expect(schedule.sleepDuration.inMinutes, 450);
    });

    test('durationString formats correctly', () {
      final schedule = SleepSchedule.defaultSchedule();
      expect(schedule.durationString, '7h 30m');
    });

    test('copyWith preserves unchanged fields', () {
      final original = SleepSchedule.defaultSchedule();
      final updated  = original.copyWith(isEnabled: true);
      expect(updated.isEnabled,  isTrue);
      expect(updated.startTime,  original.startTime);
      expect(updated.endTime,    original.endTime);
    });

    test('equality is structural', () {
      final a = SleepSchedule.defaultSchedule();
      final b = SleepSchedule.defaultSchedule();
      expect(a, equals(b));
    });

    test('same-day window duration', () {
      const schedule = SleepSchedule(
        isEnabled: false,
        startTime: TimeOfDay(hour: 2,  minute: 0),
        endTime:   TimeOfDay(hour: 8,  minute: 0),
      );
      // 02:00 → 08:00 = 6 hours
      expect(schedule.sleepDuration.inHours, 6);
    });
  });
}
