// lib/features/schedule/presentation/screens/home_screen.dart
//
// The main configuration screen for Sleep Lock.
//
// Design:
//   - Dark, premium aesthetic with subtle glow effects
//   - Clear status indicator (Device Owner status, schedule state)
//   - Time pickers for start/end of sleep window
//   - Enable/disable toggle with animated state transitions
//   - Navigation to Settings → Remove Sleep Lock (escape hatch)

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../providers/schedule_provider.dart';
import '../../../lock/presentation/screens/lock_screen.dart';
import 'remove_screen.dart';
import 'accessibility_setup_screen.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/extensions/time_of_day_extension.dart';

/// The main screen shown when the app is open and NOT in kiosk mode.
class HomeScreen extends StatefulWidget {
  final ScheduleProvider provider;

  const HomeScreen({super.key, required this.provider});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _pulseController;
  late final Animation<double>    _pulseAnimation;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    // Subtle pulse animation on the status indicator
    _pulseController = AnimationController(
      vsync:    this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 0.6, end: 1.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    // Initialize provider after frame (avoids setState during build)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.provider.initialize();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pulseController.dispose();
    super.dispose();
  }

  /// Called when the app resumes from background (e.g. returning from
  /// Accessibility Settings). Re-checks the accessibility service status.
  @override
  void didChangeAppLifecycleState(AppLifecycleState lifecycleState) {
    if (lifecycleState == AppLifecycleState.resumed) {
      widget.provider.checkAccessibilityEnabled();
      widget.provider.recheckExactAlarmPermission();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.provider,
      builder: (context, _) {
        final state = widget.provider.state;

        // Navigate to lock screen if kiosk just became active
        if (state.status == SleepLockStatus.locked) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(
                  builder: (_) => LockScreen(
                    endTime:  state.schedule.endTime,
                    provider: widget.provider,
                  ),
                ),
              );
            }
          });
        }

        return Scaffold(
          backgroundColor: AppTheme.surfaceDark,
          body: SafeArea(
            child: state.status == SleepLockStatus.loading
                ? const _LoadingView()
                : CustomScrollView(
                    slivers: [
                      _buildSliverAppBar(),
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        sliver: SliverList(
                          delegate: SliverChildListDelegate([
                            const SizedBox(height: 8),
                            _DeviceOwnerBanner(state: state, provider: widget.provider),
                            _AccessibilityBanner(state: state, provider: widget.provider),
                            const SizedBox(height: 20),
                            _StatusCard(state: state, pulseAnimation: _pulseAnimation),
                            const SizedBox(height: 20),
                            _ScheduleCard(state: state, provider: widget.provider),
                            const SizedBox(height: 20),
                            _DurationCard(state: state),
                            const SizedBox(height: 20),
                            _EnableButton(state: state, provider: widget.provider),
                            const SizedBox(height: 12),
                            _TestKioskButton(state: state, provider: widget.provider),
                            const SizedBox(height: 32),
                            _SettingsSection(provider: widget.provider),
                            const SizedBox(height: 40),
                          ]),
                        ),
                      ),
                    ],
                  ),
          ),
        );
      },
    );
  }

  Widget _buildSliverAppBar() {
    return SliverAppBar(
      expandedHeight:  120,
      floating:        false,
      pinned:          true,
      backgroundColor: AppTheme.surfaceDark,
      elevation:       0,
      flexibleSpace: FlexibleSpaceBar(
        titlePadding: const EdgeInsets.only(left: 20, bottom: 16),
        title: Row(
          children: [
            const Text('🌙', style: TextStyle(fontSize: 20)),
            const SizedBox(width: 8),
            Text(
              'Sleep Lock',
              style: GoogleFonts.inter(
                fontSize:   20,
                fontWeight: FontWeight.w800,
                color:      AppTheme.textPrimary,
                letterSpacing: 0.3,
              ),
            ),
          ],
        ),
        background: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end:   Alignment.bottomCenter,
              colors: [Color(0xFF0D1220), AppTheme.surfaceDark],
            ),
          ),
        ),
      ),
      actions: [
        IconButton(
          icon:    const Icon(Icons.settings_outlined, color: AppTheme.textSecondary),
          tooltip: 'Settings',
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => RemoveScreen(provider: widget.provider),
            ),
          ),
        ),
        const SizedBox(width: 8),
      ],
    );
  }
}

// ──────────────────────────────────────────────────────────────────────────────
// LOADING VIEW
// ──────────────────────────────────────────────────────────────────────────────

class _LoadingView extends StatelessWidget {
  const _LoadingView();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(color: AppTheme.accentPrimary),
          SizedBox(height: 16),
          Text('Initialising Sleep Lock…',
              style: TextStyle(color: AppTheme.textSecondary)),
        ],
      ),
    );
  }
}

// ──────────────────────────────────────────────────────────────────────────────
// DEVICE OWNER BANNER
// ──────────────────────────────────────────────────────────────────────────────

class _DeviceOwnerBanner extends StatelessWidget {
  final ScheduleState    state;
  final ScheduleProvider provider;

  const _DeviceOwnerBanner({required this.state, required this.provider});

  @override
  Widget build(BuildContext context) {
    if (state.isDeviceOwner) {
      return _buildSuccessBanner();
    }
    return _buildWarningBanner(context);
  }

  Widget _buildSuccessBanner() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color:        const Color(0xFF0D2818),
        borderRadius: BorderRadius.circular(12),
        border: const Border.fromBorderSide(
          BorderSide(color: Color(0xFF1E5C34), width: 1),
        ),
      ),
      child: const Row(
        children: [
          Icon(Icons.verified_rounded, color: Color(0xFF4ADE80), size: 18),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Device Owner active — Full kiosk mode enabled',
              style: TextStyle(color: Color(0xFF4ADE80), fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWarningBanner(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color:        const Color(0xFF2A1810),
        borderRadius: BorderRadius.circular(12),
        border: const Border.fromBorderSide(
          BorderSide(color: Color(0xFF7C3400), width: 1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: Color(0xFFF59E0B), size: 18),
              SizedBox(width: 8),
              Text(
                'Device Owner not active',
                style: TextStyle(color: Color(0xFFF59E0B), fontWeight: FontWeight.w700, fontSize: 14),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Kiosk mode will be limited (pinned mode only). '
            'Run the ADB setup command to enable full kiosk lock.',
            style: TextStyle(color: Color(0xFF92400E), fontSize: 12),
          ),
          const SizedBox(height: 10),
          OutlinedButton(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => RemoveScreen(provider: provider)),
              );
            },
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 36),
              side: const BorderSide(color: Color(0xFFF59E0B)),
              foregroundColor: const Color(0xFFF59E0B),
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
            child: const Text('View Setup Guide', style: TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
  }
}

// ──────────────────────────────────────────────────────────────────────────────
// ACCESSIBILITY BANNER
// ──────────────────────────────────────────────────────────────────────────────

/// Shown when the accessibility service has NOT been granted.
/// Without it, the user can escape pinned mode via the long-press gesture.
///
/// Hidden when: accessibility IS enabled, or kiosk is currently active.
class _AccessibilityBanner extends StatelessWidget {
  final ScheduleState    state;
  final ScheduleProvider provider;

  const _AccessibilityBanner({required this.state, required this.provider});

  @override
  Widget build(BuildContext context) {
    // Hide if already enabled or currently locked
    if (state.isAccessibilityEnabled ||
        state.status == SleepLockStatus.locked) {
      return const SizedBox.shrink();
    }

    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color:        const Color(0xFF1A1200),
        borderRadius: BorderRadius.circular(12),
        border:       Border.all(color: const Color(0xFF78350F), width: 1),
      ),
      child: Row(
        children: [
          const Icon(Icons.accessibility_new_rounded,
              color: Color(0xFFFBBF24), size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Enable Accessibility Service to prevent escape from sleep lock',
              style: GoogleFonts.inter(
                color:    const Color(0xFFFCD34D),
                fontSize: 12,
                height:   1.4,
              ),
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => AccessibilitySetupScreen(provider: provider),
                ),
              );
            },
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 36),
              side: const BorderSide(color: Color(0xFFF59E0B)),
              foregroundColor: const Color(0xFFF59E0B),
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
            child: const Text('Setup Guide', style: TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
  }
}

// ──────────────────────────────────────────────────────────────────────────────
// STATUS CARD
// ──────────────────────────────────────────────────────────────────────────────

class _StatusCard extends StatelessWidget {
  final ScheduleState    state;
  final Animation<double> pulseAnimation;

  const _StatusCard({required this.state, required this.pulseAnimation});

  @override
  Widget build(BuildContext context) {
    final (label, sublabel, color, icon) = _getStatusInfo();

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: AppTheme.cardGradient,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.borderColor),
        boxShadow: [
          BoxShadow(
            color:        color.withAlpha(30),
            blurRadius:   20,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Row(
        children: [
          // Animated status indicator dot
          AnimatedBuilder(
            animation: pulseAnimation,
            builder: (context, _) => Container(
              width:  12,
              height: 12,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color.withAlpha((pulseAnimation.value * 255).toInt()),
                boxShadow: [BoxShadow(color: color.withAlpha(80), blurRadius: 8, spreadRadius: 2)],
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: GoogleFonts.inter(
                    color:      AppTheme.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize:   16,
                  ),
                ),
                const SizedBox(height: 2),
                Text(sublabel, style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
              ],
            ),
          ),
          Icon(icon, color: color, size: 28),
        ],
      ),
    );
  }

  (String, String, Color, IconData) _getStatusInfo() {
    return switch (state.status) {
      SleepLockStatus.locked    => ('Sleep Lock Active',         'Kiosk mode is ON',              const Color(0xFF4ADE80), Icons.lock_rounded),
      SleepLockStatus.scheduled => ('Schedule Active',           'Waiting for sleep window…',      AppTheme.accentPrimary, Icons.schedule_rounded),
      SleepLockStatus.idle      => ('Schedule Off',              'Ready to protect your sleep',    AppTheme.textSecondary, Icons.lock_open_rounded),
      SleepLockStatus.notDeviceOwner => ('Limited Mode',         'Device Owner not set — see setup', const Color(0xFFF59E0B), Icons.warning_rounded),
      SleepLockStatus.error     => ('Error',                     state.errorMessage ?? 'Unknown',  AppTheme.dangerColor,   Icons.error_rounded),
      SleepLockStatus.loading   => ('Loading…',                  'Please wait',                   AppTheme.textMuted,     Icons.hourglass_empty),
    };
  }
}

// ──────────────────────────────────────────────────────────────────────────────
// SCHEDULE CARD
// ──────────────────────────────────────────────────────────────────────────────

class _ScheduleCard extends StatelessWidget {
  final ScheduleState    state;
  final ScheduleProvider provider;

  const _ScheduleCard({required this.state, required this.provider});

  @override
  Widget build(BuildContext context) {
    final bool editable = state.status != SleepLockStatus.locked &&
                          state.status != SleepLockStatus.loading;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: AppTheme.cardGradient,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _CardTitle(icon: Icons.bedtime_rounded, title: 'Sleep Schedule'),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: _TimePickerButton(
                  label:    'Bedtime',
                  time:     state.schedule.startTime,
                  icon:     Icons.nights_stay_rounded,
                  enabled:  editable,
                  onTap: () async {
                    final picked = await showTimePicker(
                      context:      context,
                      initialTime:  state.schedule.startTime,
                      helpText:     'SELECT BEDTIME',
                      builder: (ctx, child) => _themedTimePicker(ctx, child),
                    );
                    if (picked != null) provider.setStartTime(picked);
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Column(
                  children: [
                    const Icon(Icons.arrow_forward_rounded, color: AppTheme.textMuted, size: 18),
                    const SizedBox(height: 4),
                    Text('to', style: GoogleFonts.inter(color: AppTheme.textMuted, fontSize: 11)),
                  ],
                ),
              ),
              Expanded(
                child: _TimePickerButton(
                  label:    'Wake up',
                  time:     state.schedule.endTime,
                  icon:     Icons.wb_sunny_rounded,
                  enabled:  editable,
                  onTap: () async {
                    final picked = await showTimePicker(
                      context:      context,
                      initialTime:  state.schedule.endTime,
                      helpText:     'SELECT WAKE TIME',
                      builder: (ctx, child) => _themedTimePicker(ctx, child),
                    );
                    if (picked != null) provider.setEndTime(picked);
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Applies the dark theme to the system time picker dialog.
  Widget _themedTimePicker(BuildContext context, Widget? child) {
    return Theme(
      data: ThemeData.dark().copyWith(
        colorScheme: const ColorScheme.dark(
          primary:   AppTheme.accentPrimary,
          surface:   AppTheme.surfaceMid,
          onSurface: AppTheme.textPrimary,
        ),
        timePickerTheme: TimePickerThemeData(
          backgroundColor: AppTheme.surfaceDark,
          hourMinuteColor: AppTheme.surfaceMid,
          dayPeriodColor:  AppTheme.surfaceMid,
          dialBackgroundColor: AppTheme.surfaceMid,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        ),
      ),
      child: child!,
    );
  }
}

class _TimePickerButton extends StatelessWidget {
  final String    label;
  final TimeOfDay time;
  final IconData  icon;
  final bool      enabled;
  final VoidCallback onTap;

  const _TimePickerButton({
    required this.label,
    required this.time,
    required this.icon,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: AnimatedOpacity(
        opacity:  enabled ? 1.0 : 0.5,
        duration: const Duration(milliseconds: 200),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
          decoration: BoxDecoration(
            color:        AppTheme.surfaceDark,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: enabled ? AppTheme.accentPrimary.withAlpha(100) : AppTheme.borderColor,
              width: 1.5,
            ),
          ),
          child: Column(
            children: [
              Icon(icon, color: AppTheme.accentPrimary, size: 20),
              const SizedBox(height: 8),
              Text(
                time.toFormattedString(),
                style: GoogleFonts.inter(
                  color:      AppTheme.textPrimary,
                  fontWeight: FontWeight.w700,
                  fontSize:   17,
                ),
              ),
              const SizedBox(height: 4),
              Text(label, style: const TextStyle(color: AppTheme.textSecondary, fontSize: 11)),
            ],
          ),
        ),
      ),
    );
  }
}

// ──────────────────────────────────────────────────────────────────────────────
// DURATION CARD
// ──────────────────────────────────────────────────────────────────────────────

class _DurationCard extends StatelessWidget {
  final ScheduleState state;

  const _DurationCard({required this.state});

  @override
  Widget build(BuildContext context) {
    final duration = state.schedule.durationString;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1A1040), Color(0xFF0D0A20)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.accentPrimary.withAlpha(50)),
      ),
      child: Row(
        children: [
          Container(
            width:  44,
            height: 44,
            decoration: BoxDecoration(
              color:        AppTheme.accentPrimary.withAlpha(25),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.bedtime_outlined, color: AppTheme.accentPrimary, size: 22),
          ),
          const SizedBox(width: 14),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Sleep Duration', style: GoogleFonts.inter(color: AppTheme.textSecondary, fontSize: 12)),
              const SizedBox(height: 2),
              Text(
                duration,
                style: GoogleFonts.inter(
                  color:      AppTheme.textPrimary,
                  fontWeight: FontWeight.w800,
                  fontSize:   22,
                ),
              ),
            ],
          ),
          const Spacer(),
          Text(
            _getSleepQuality(state.schedule.sleepDuration),
            style: GoogleFonts.inter(
              color:      const Color(0xFF4ADE80),
              fontWeight: FontWeight.w600,
              fontSize:   12,
            ),
          ),
        ],
      ),
    );
  }

  String _getSleepQuality(Duration duration) {
    final hours = duration.inMinutes / 60;
    if (hours >= 7 && hours <= 9) return '✓ Optimal';
    if (hours >= 6 && hours < 7)  return '⚠ Low';
    if (hours > 9)                 return '⚠ Long';
    return '✗ Critical';
  }
}

// ──────────────────────────────────────────────────────────────────────────────
// ENABLE / DISABLE BUTTON
// ──────────────────────────────────────────────────────────────────────────────

class _EnableButton extends StatelessWidget {
  final ScheduleState    state;
  final ScheduleProvider provider;

  const _EnableButton({required this.state, required this.provider});

  @override
  Widget build(BuildContext context) {
    final isScheduled = state.schedule.isEnabled &&
                        state.status != SleepLockStatus.locked;
    final isLocked    = state.status == SleepLockStatus.locked;

    if (isLocked) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 18),
        decoration: BoxDecoration(
          color:        const Color(0xFF0D2818),
          borderRadius: BorderRadius.circular(14),
          border:       Border.all(color: const Color(0xFF1E5C34)),
        ),
        child: Column(
          children: [
            const Icon(Icons.lock_rounded, color: Color(0xFF4ADE80), size: 28),
            const SizedBox(height: 8),
            Text(
              'Kiosk Active',
              style: GoogleFonts.inter(
                color:      const Color(0xFF4ADE80),
                fontWeight: FontWeight.w700,
                fontSize:   16,
              ),
            ),
            const SizedBox(height: 4),
            const Text('Phone is locked', style: TextStyle(color: Color(0xFF1E5C34), fontSize: 12)),
          ],
        ),
      );
    }

    if (!state.canScheduleExactAlarms && !isScheduled) {
      return Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF2A1810),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFF7C3400)),
            ),
            child: const Text(
              '⚠ Exact alarm permission required on Android 12+.\n'
              'Tap below to grant it in Settings.',
              style: TextStyle(color: Color(0xFFF59E0B), fontSize: 13),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: () async {
              await provider.openExactAlarmSettings();
              await Future.delayed(const Duration(milliseconds: 500));
              await provider.recheckExactAlarmPermission();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFF59E0B),
              minimumSize:     const Size(double.infinity, 54),
            ),
            child: const Text('Grant Alarm Permission', style: TextStyle(color: Colors.black)),
          ),
        ],
      );
    }

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      child: isScheduled
          ? OutlinedButton.icon(
              key:      const ValueKey('disable'),
              onPressed: provider.disableSchedule,
              icon:     const Icon(Icons.lock_open_rounded, size: 20),
              label:    const Text('Disable Sleep Schedule'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppTheme.dangerColor,
                side: const BorderSide(color: AppTheme.dangerColor),
                minimumSize: const Size(double.infinity, 54),
              ),
            )
          : ElevatedButton.icon(
              key:      const ValueKey('enable'),
              onPressed: provider.enableSchedule,
              icon:     const Icon(Icons.bedtime_rounded, size: 20),
              label:    const Text('Enable Sleep Schedule'),
            ),
    );
  }
}

// ──────────────────────────────────────────────────────────────────────────────
// TEST KIOSK BUTTON
// ──────────────────────────────────────────────────────────────────────────────

/// A testing convenience button that immediately activates or deactivates
/// kiosk mode without waiting for the alarm schedule.
///
/// Visually distinguished from the main enable button with a dashed border
/// and a "TEST" label so it's never confused for a production control.
class _TestKioskButton extends StatefulWidget {
  final ScheduleState    state;
  final ScheduleProvider provider;

  const _TestKioskButton({required this.state, required this.provider});

  @override
  State<_TestKioskButton> createState() => _TestKioskButtonState();
}

class _TestKioskButtonState extends State<_TestKioskButton> {
  bool _loading = false;

  @override
  Widget build(BuildContext context) {
    final isLocked = widget.state.status == SleepLockStatus.locked;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Label
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color:        AppTheme.accentSecondary.withAlpha(30),
                borderRadius: BorderRadius.circular(4),
                border:       Border.all(color: AppTheme.accentSecondary.withAlpha(80)),
              ),
              child: Text(
                'TEST',
                style: GoogleFonts.robotoMono(
                  color:       AppTheme.accentSecondary,
                  fontSize:    10,
                  fontWeight:  FontWeight.w700,
                  letterSpacing: 1.0,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              'Immediate Control',
              style: GoogleFonts.inter(
                color:    AppTheme.textMuted,
                fontSize: 12,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),

        // Button
        SizedBox(
          width:  double.infinity,
          height: 48,
          child: _loading
              ? const Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.accentSecondary)))
              : isLocked
                  ? _buildStopButton()
                  : _buildLockNowButton(),
        ),
      ],
    );
  }

  Widget _buildLockNowButton() {
    return OutlinedButton.icon(
      onPressed: _activateNow,
      icon:  const Icon(Icons.lock_clock_rounded, size: 18, color: AppTheme.accentSecondary),
      label: Text(
        'Lock Now  (Test)',
        style: GoogleFonts.inter(
          color:      AppTheme.accentSecondary,
          fontSize:   14,
          fontWeight: FontWeight.w600,
        ),
      ),
      style: OutlinedButton.styleFrom(
        side: BorderSide(
          color: AppTheme.accentSecondary.withAlpha(150),
          width: 1.5,
          // Dashed style via custom painter isn't possible with OutlinedButton,
          // so we use a slightly transparent border to hint at "test" nature.
        ),
        shape:           RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        backgroundColor: AppTheme.accentSecondary.withAlpha(10),
        minimumSize:     const Size(double.infinity, 48),
      ),
    );
  }

  Widget _buildStopButton() {
    return OutlinedButton.icon(
      onPressed: _deactivateNow,
      icon:  const Icon(Icons.lock_open_rounded, size: 18, color: Color(0xFF4ADE80)),
      label: Text(
        'Stop Test Kiosk',
        style: GoogleFonts.inter(
          color:      const Color(0xFF4ADE80),
          fontSize:   14,
          fontWeight: FontWeight.w600,
        ),
      ),
      style: OutlinedButton.styleFrom(
        side:            const BorderSide(color: Color(0xFF4ADE80), width: 1.5),
        shape:           RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        backgroundColor: const Color(0xFF0D2818),
        minimumSize:     const Size(double.infinity, 48),
      ),
    );
  }

  Future<void> _activateNow() async {
    setState(() => _loading = true);
    await widget.provider.activateKioskNow();
    if (mounted) setState(() => _loading = false);

    // Navigate to lock screen if kiosk activated
    if (mounted && widget.provider.state.status == SleepLockStatus.locked) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => LockScreen(
            endTime:  widget.state.schedule.endTime,
            provider: widget.provider,
          ),
        ),
      );
    }
  }

  Future<void> _deactivateNow() async {
    setState(() => _loading = true);
    await widget.provider.deactivateKioskNow();
    if (mounted) setState(() => _loading = false);
  }
}

// ──────────────────────────────────────────────────────────────────────────────
// SETTINGS SECTION
// ──────────────────────────────────────────────────────────────────────────────

class _SettingsSection extends StatelessWidget {
  final ScheduleProvider provider;

  const _SettingsSection({required this.provider});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(left: 4, bottom: 12),
          child: Text(
            'SETTINGS',
            style: TextStyle(
              color:       AppTheme.textMuted,
              fontSize:    11,
              fontWeight:  FontWeight.w700,
              letterSpacing: 1.5,
            ),
          ),
        ),
        _SettingsRow(
          icon:     Icons.shield_outlined,
          label:    'Remove Sleep Lock',
          sublabel: 'Escape hatch — requires confirmation',
          color:    AppTheme.dangerColor,
          onTap:    () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => RemoveScreen(provider: provider)),
          ),
        ),
      ],
    );
  }
}

class _SettingsRow extends StatelessWidget {
  final IconData  icon;
  final String    label;
  final String    sublabel;
  final Color     color;
  final VoidCallback onTap;

  const _SettingsRow({
    required this.icon,
    required this.label,
    required this.sublabel,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color:        AppTheme.surfaceMid,
          borderRadius: BorderRadius.circular(14),
          border:       Border.all(color: AppTheme.borderColor),
        ),
        child: Row(
          children: [
            Container(
              width: 38, height: 38,
              decoration: BoxDecoration(
                color:        color.withAlpha(20),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 14)),
                  const SizedBox(height: 2),
                  Text(sublabel, style: const TextStyle(color: AppTheme.textMuted, fontSize: 12)),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: AppTheme.textMuted, size: 20),
          ],
        ),
      ),
    );
  }
}

// ──────────────────────────────────────────────────────────────────────────────
// SHARED CARD TITLE
// ──────────────────────────────────────────────────────────────────────────────

class _CardTitle extends StatelessWidget {
  final IconData icon;
  final String   title;

  const _CardTitle({required this.icon, required this.title});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: AppTheme.accentPrimary, size: 18),
        const SizedBox(width: 8),
        Text(
          title,
          style: GoogleFonts.inter(
            color:      AppTheme.textPrimary,
            fontWeight: FontWeight.w700,
            fontSize:   15,
          ),
        ),
      ],
    );
  }
}
