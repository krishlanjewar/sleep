// lib/features/lock/presentation/screens/lock_screen.dart
//
// The kiosk lock screen displayed during active sleep hours.
//
// Design constraints (from specification):
//   - Pure black background (#000000)
//   - Moon emoji, "Sleep Time" title, subtitle with end time
//   - Only one interactive element: "Emergency Call" button
//   - No animations, no distractions, minimal design
//
// Architecture note:
//   This screen is NOT a dialog or overlay — it replaces the route stack.
//   When kiosk mode activates, HomeScreen pushes this screen via
//   Navigator.pushReplacement. When kiosk ends, this screen calls pop().
//
//   Lock Task Mode is managed by MainActivity (Kotlin) — this screen is
//   the Flutter UI layer. The kiosk constraint (no back, no home, no recents)
//   is enforced natively, not here.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../schedule/presentation/providers/schedule_provider.dart';
import '../../../../core/extensions/time_of_day_extension.dart';
import '../../../../core/services/platform_channel_service.dart';

/// The full-screen lock interface shown during sleep hours.
///
/// Intentionally sparse: one clock face, one message, one button.
class LockScreen extends StatefulWidget {
  final TimeOfDay        endTime;
  final ScheduleProvider provider;

  const LockScreen({
    super.key,
    required this.endTime,
    required this.provider,
  });

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  late final Stream<DateTime> _clockStream;

  @override
  void initState() {
    super.initState();

    // Update the clock every minute
    _clockStream = Stream.periodic(
      const Duration(minutes: 1),
      (_) => DateTime.now(),
    ).asBroadcastStream();

    // Hide system UI for maximum immersion in kiosk
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

    // Listen for native kiosk deactivation (when sleep window ends)
    widget.provider.addListener(_onProviderStateChange);
  }

  @override
  void dispose() {
    widget.provider.removeListener(_onProviderStateChange);
    // Restore system UI when leaving lock screen
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  /// Called when the provider state changes — detects kiosk deactivation.
  void _onProviderStateChange() {
    final status = widget.provider.state.status;
    if (status != SleepLockStatus.locked && mounted) {
      // Kiosk has ended — return to home screen
      Navigator.of(context).pushNamedAndRemoveUntil('/', (_) => false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: Colors.black,
        body: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    return StreamBuilder<DateTime>(
      stream: _clockStream,
      initialData: DateTime.now(),
      builder: (context, snapshot) {
        final now     = snapshot.data ?? DateTime.now();
        final timeStr = _formatTime(now);
        final dateStr = _formatDate(now);

        return SizedBox.expand(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const SizedBox(height: 60), // Top spacer

              // ── CENTER CONTENT ──────────────────────────────────────────
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Moon icon
                  const Text(
                    '🌙',
                    style: TextStyle(fontSize: 72),
                    semanticsLabel: 'Moon',
                  ),
                  const SizedBox(height: 28),

                  // Current time (large clock)
                  Text(
                    timeStr,
                    style: GoogleFonts.inter(
                      color:       Colors.white,
                      fontSize:    56,
                      fontWeight:  FontWeight.w200,
                      letterSpacing: -1,
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Current date
                  Text(
                    dateStr,
                    style: GoogleFonts.inter(
                      color:      const Color(0x99FFFFFF),  // 60% opacity
                      fontSize:   15,
                      fontWeight: FontWeight.w300,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 44),

                  // "Sleep Time" title
                  Text(
                    'Sleep Time',
                    style: GoogleFonts.inter(
                      color:      Colors.white,
                      fontSize:   28,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Subtitle
                  Text(
                    'Your phone is locked until:',
                    style: GoogleFonts.inter(
                      color:      const Color(0x80FFFFFF),  // 50% opacity
                      fontSize:   14,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                  const SizedBox(height: 8),

                  // End time — shown prominently
                  Text(
                    widget.endTime.toFormattedString(),
                    style: GoogleFonts.inter(
                      color:      Colors.white,
                      fontSize:   22,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),

              // ── BOTTOM — EMERGENCY BUTTON ONLY ─────────────────────────
              Padding(
                padding: const EdgeInsets.only(bottom: 52, left: 60, right: 60),
                child: _EmergencyButton(
                  onPressed: _openEmergencyDialer,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _openEmergencyDialer() async {
    final service = PlatformChannelService();
    await service.openEmergencyDialer();
  }

  /// Formats DateTime as "10:30 PM" or "22:30" based on system locale.
  String _formatTime(DateTime dt) {
    final hour     = dt.hour;
    final minute   = dt.minute.toString().padLeft(2, '0');
    final isPm     = hour >= 12;
    final hour12   = hour > 12 ? hour - 12 : (hour == 0 ? 12 : hour);
    final amPm     = isPm ? 'PM' : 'AM';
    return '$hour12:$minute $amPm';
  }

  /// Formats DateTime as "Thursday, July 31"
  String _formatDate(DateTime dt) {
    const days   = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
    const months = ['January', 'February', 'March', 'April', 'May', 'June',
                    'July', 'August', 'September', 'October', 'November', 'December'];
    return '${days[dt.weekday - 1]}, ${months[dt.month - 1]} ${dt.day}';
  }
}

// ──────────────────────────────────────────────────────────────────────────────
// EMERGENCY CALL BUTTON
// ──────────────────────────────────────────────────────────────────────────────

/// The only interactive element on the lock screen.
///
/// Design: minimal, clearly labelled, not accidentally tappable.
/// Styled as an outlined button on pure black so it's visible but not prominent.
class _EmergencyButton extends StatelessWidget {
  final VoidCallback onPressed;

  const _EmergencyButton({required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width:  double.infinity,
      height: 48,
      child: OutlinedButton.icon(
        onPressed: onPressed,
        icon:  const Icon(Icons.phone_in_talk_rounded, size: 16, color: Colors.white70),
        label: Text(
          'Emergency Call',
          style: GoogleFonts.inter(
            color:       Colors.white70,
            fontSize:    14,
            fontWeight:  FontWeight.w500,
            letterSpacing: 0.5,
          ),
        ),
        style: OutlinedButton.styleFrom(
          side:             const BorderSide(color: Color(0x40FFFFFF), width: 1),
          shape:            RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          backgroundColor:  const Color(0x0AFFFFFF),  // 4% white
        ),
      ),
    );
  }
}
