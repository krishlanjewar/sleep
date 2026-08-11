// lib/features/schedule/presentation/screens/accessibility_setup_screen.dart
//
// A full-screen setup guide that walks the user step-by-step through
// enabling the Sleep Lock Accessibility Service.
//
// Why this screen exists:
//   Without the Accessibility Service, the user can escape pinned kiosk
//   mode via the "Stop pinning?" long-press gesture. This screen removes
//   friction by showing exactly what to tap, with live status detection.

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../providers/schedule_provider.dart';
import '../../../../core/theme/app_theme.dart';

class AccessibilitySetupScreen extends StatefulWidget {
  final ScheduleProvider provider;

  const AccessibilitySetupScreen({super.key, required this.provider});

  @override
  State<AccessibilitySetupScreen> createState() =>
      _AccessibilitySetupScreenState();
}

class _AccessibilitySetupScreenState extends State<AccessibilitySetupScreen>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  bool _isEnabled        = false;
  bool _openedSettings   = false;
  bool _checking         = false;
  late final AnimationController _successController;
  late final Animation<double>   _successScale;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _successController = AnimationController(
      vsync:    this,
      duration: const Duration(milliseconds: 600),
    );
    _successScale = CurvedAnimation(
      parent: _successController,
      curve:  Curves.elasticOut,
    );

    _checkStatus();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _successController.dispose();
    super.dispose();
  }

  /// Auto-check when user returns from Settings
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _openedSettings) {
      _checkStatus();
    }
  }

  Future<void> _checkStatus() async {
    setState(() => _checking = true);
    await widget.provider.checkAccessibilityEnabled();
    final enabled = widget.provider.state.isAccessibilityEnabled;
    setState(() {
      _isEnabled = enabled;
      _checking  = false;
    });
    if (enabled) {
      _successController.forward();
      // Auto-pop after showing success for 2 seconds
      await Future.delayed(const Duration(seconds: 2));
      if (mounted) Navigator.of(context).pop();
    }
  }

  Future<void> _openSettings() async {
    setState(() => _openedSettings = true);
    await widget.provider.openAccessibilitySettings();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.surfaceDark,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation:       0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded,
              color: AppTheme.textMuted, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          'Setup Guide',
          style: GoogleFonts.inter(
            color:      AppTheme.textPrimary,
            fontSize:   16,
            fontWeight: FontWeight.w600,
          ),
        ),
        centerTitle: true,
      ),
      body: _isEnabled ? _buildSuccessView() : _buildSetupView(),
    );
  }

  // ────────────────────────────────────────────────────────────────────────────
  // SUCCESS VIEW
  // ────────────────────────────────────────────────────────────────────────────

  Widget _buildSuccessView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ScaleTransition(
              scale: _successScale,
              child: Container(
                width:       100,
                height:      100,
                decoration:  const BoxDecoration(
                  color:       Color(0xFF0D2818),
                  shape:       BoxShape.circle,
                ),
                child: const Icon(Icons.check_circle_rounded,
                    color: Color(0xFF4ADE80), size: 56),
              ),
            ),
            const SizedBox(height: 28),
            Text(
              'Protection Active!',
              style: GoogleFonts.inter(
                color:      const Color(0xFF4ADE80),
                fontSize:   24,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Sleep Lock will now block escape attempts\nduring your sleep schedule.',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                color:    AppTheme.textMuted,
                fontSize: 14,
                height:   1.6,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Returning to home screen…',
              style: GoogleFonts.inter(
                color:    AppTheme.textMuted.withAlpha(120),
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ────────────────────────────────────────────────────────────────────────────
  // SETUP STEPS VIEW
  // ────────────────────────────────────────────────────────────────────────────

  Widget _buildSetupView() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header ──────────────────────────────────────────────────────────
          _buildHeader(),
          const SizedBox(height: 32),

          // ── Steps ────────────────────────────────────────────────────────────
          _buildStep(
            number:     1,
            icon:       Icons.touch_app_rounded,
            iconColor:  AppTheme.accentSecondary,
            title:      'Tap "Open Accessibility Settings"',
            description: 'Press the button at the bottom of this screen. '
                         'Android will open the Accessibility Settings page.',
            isFirst:    true,
          ),
          _buildStep(
            number:     2,
            icon:       Icons.format_list_bulleted_rounded,
            iconColor:  const Color(0xFFA78BFA),
            title:      'Find "Installed Services"',
            description: 'Scroll down in Accessibility Settings and tap '
                         '"Installed Services" or "Downloaded Apps".',
          ),
          _buildStep(
            number:     3,
            icon:       Icons.shield_rounded,
            iconColor:  const Color(0xFFFBBF24),
            title:      'Select "Sleep Lock Protection"',
            description: 'Find "Sleep Lock Protection" in the list and tap on it.',
          ),
          _buildStep(
            number:     4,
            icon:       Icons.toggle_on_rounded,
            iconColor:  const Color(0xFF4ADE80),
            title:      'Toggle it ON and confirm',
            description: 'Tap the toggle switch at the top of the screen. '
                         'Android will ask for confirmation — tap "Allow".',
            isLast:     true,
          ),

          const SizedBox(height: 8),

          // ── MIUI Note ─────────────────────────────────────────────────────
          _buildMiuiNote(),
          const SizedBox(height: 28),

          // ── Open Settings Button ──────────────────────────────────────────
          _buildOpenSettingsButton(),
          const SizedBox(height: 16),

          // ── Manual Check Button ───────────────────────────────────────────
          if (_openedSettings) _buildCheckButton(),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Shield icon with glow
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color:  AppTheme.accentPrimary.withAlpha(20),
            shape:  BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color:      AppTheme.accentPrimary.withAlpha(40),
                blurRadius: 24,
                spreadRadius: 2,
              ),
            ],
          ),
          child: const Icon(Icons.security_rounded,
              color: AppTheme.accentPrimary, size: 36),
        ),
        const SizedBox(height: 20),
        Text(
          'Enable Escape Prevention',
          style: GoogleFonts.inter(
            color:      AppTheme.textPrimary,
            fontSize:   22,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Follow these 4 steps to stop the long-press escape gesture '
          'from unlocking your phone during sleep hours.',
          style: GoogleFonts.inter(
            color:    AppTheme.textMuted,
            fontSize: 13,
            height:   1.6,
          ),
        ),
      ],
    );
  }

  Widget _buildStep({
    required int    number,
    required IconData icon,
    required Color  iconColor,
    required String title,
    required String description,
    bool isFirst = false,
    bool isLast  = false,
  }) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Left column: number circle + connector line
          Column(
            children: [
              // Step number circle
              Container(
                width:  40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: iconColor.withAlpha(20),
                  border: Border.all(color: iconColor.withAlpha(100), width: 1.5),
                ),
                child: Center(
                  child: Text(
                    '$number',
                    style: GoogleFonts.robotoMono(
                      color:      iconColor,
                      fontSize:   15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              // Connector line (not shown after last step)
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 1.5,
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end:   Alignment.bottomCenter,
                        colors: [
                          iconColor.withAlpha(80),
                          iconColor.withAlpha(10),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 16),
          // Right column: step content
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 24, top: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(icon, color: iconColor, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          title,
                          style: GoogleFonts.inter(
                            color:      AppTheme.textPrimary,
                            fontSize:   14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    description,
                    style: GoogleFonts.inter(
                      color:    AppTheme.textMuted,
                      fontSize: 12,
                      height:   1.6,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMiuiNote() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color:        const Color(0xFF0D0D1A),
        borderRadius: BorderRadius.circular(10),
        border:       Border.all(color: const Color(0xFF312E81), width: 1),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline_rounded,
              color: Color(0xFF818CF8), size: 16),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'On MIUI / HyperOS (Xiaomi)',
                  style: GoogleFonts.inter(
                    color:      const Color(0xFF818CF8),
                    fontSize:   12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Step 2 may be labelled "More Services" or "Special App Access". '
                  'If you don\'t see it immediately, scroll to the bottom of '
                  'Accessibility Settings.',
                  style: GoogleFonts.inter(
                    color:    const Color(0xFF94A3B8),
                    fontSize: 12,
                    height:   1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOpenSettingsButton() {
    return SizedBox(
      width:  double.infinity,
      height: 56,
      child: ElevatedButton.icon(
        onPressed: _openSettings,
        icon:  const Icon(Icons.open_in_new_rounded, size: 20),
        label: Text(
          'Open Accessibility Settings',
          style: GoogleFonts.inter(
            fontSize:   15,
            fontWeight: FontWeight.w600,
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: AppTheme.accentPrimary,
          foregroundColor: Colors.black,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          elevation: 0,
        ),
      ),
    );
  }

  Widget _buildCheckButton() {
    return SizedBox(
      width:  double.infinity,
      height: 48,
      child: OutlinedButton.icon(
        onPressed: _checking ? null : _checkStatus,
        icon: _checking
            ? const SizedBox(
                width:  16,
                height: 16,
                child:  CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.refresh_rounded, size: 18),
        label: Text(
          _checking ? 'Checking…' : 'I\'ve enabled it — Check now',
          style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w500),
        ),
        style: OutlinedButton.styleFrom(
          foregroundColor: AppTheme.textMuted,
          side: BorderSide(color: AppTheme.textMuted.withAlpha(60)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }
}
