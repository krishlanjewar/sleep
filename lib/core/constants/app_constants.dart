// lib/core/constants/app_constants.dart
//
// Central location for all compile-time constants used across the app.
// Keeping constants in one file prevents magic strings scattered across the
// codebase and makes refactoring (e.g., renaming the channel) trivial.

/// The name of the Platform Channel between Flutter and the native Kotlin layer.
/// Must match [CHANNEL] in MainActivity.kt exactly.
const String kPlatformChannel = 'com.sleeplock.app/channel';

/// SharedPreferences key used by both Flutter (for UI reads) and Kotlin
/// (for boot recovery reads without Flutter engine).
const String kPrefsName = 'sleep_lock_prefs';

/// SharedPreferences keys.
const String kKeyScheduleEnabled = 'schedule_enabled';
const String kKeyStartHour       = 'start_hour';
const String kKeyStartMinute     = 'start_minute';
const String kKeyEndHour         = 'end_hour';
const String kKeyEndMinute       = 'end_minute';

/// Default sleep schedule: 10:30 PM → 12:30 AM
const int kDefaultStartHour   = 22;
const int kDefaultStartMinute = 30;
const int kDefaultEndHour     = 0;
const int kDefaultEndMinute   = 30;

/// The exact text the user must type to initiate Device Admin removal.
/// Case-sensitive, no autocomplete, no copy button.
const String kRemovalConfirmationText =
    'I understand removing Sleep Lock will disable my discipline system.';


/// App display name shown in UI and notifications.
const String kAppName = 'Sleep Lock';

/// Emergency number shown on the lock screen dial button.
const String kEmergencyNumber = '112';
