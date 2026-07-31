// lib/core/extensions/time_of_day_extension.dart
//
// Extension methods on Flutter's TimeOfDay to reduce boilerplate
// when working with schedule times throughout the app.

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

extension TimeOfDayExtension on TimeOfDay {
  /// Formats as "10:30 PM" using the device locale.
  String toFormattedString() {
    final now  = DateTime.now();
    final dt   = DateTime(now.year, now.month, now.day, hour, minute);
    return DateFormat.jm().format(dt);  // e.g. "10:30 PM"
  }

  /// Formats as "22:30" (24-hour, zero-padded).
  String to24HourString() {
    final h = hour.toString().padLeft(2, '0');
    final m = minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  /// Converts to total minutes since midnight for comparison.
  int get totalMinutes => hour * 60 + minute;

  /// Returns true if this time falls within the [start, end] window.
  /// Handles overnight windows (e.g. 22:30 → 06:00).
  bool isWithin(TimeOfDay start, TimeOfDay end) {
    final current = totalMinutes;
    final s       = start.totalMinutes;
    final e       = end.totalMinutes;
    if (s > e) {
      // Overnight window: e.g. 22:30 → 06:00
      return current >= s || current < e;
    }
    return current >= s && current < e;
  }

  /// Returns a [DateTime] for today at this time.
  DateTime toDateTimeToday() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day, hour, minute);
  }
}
