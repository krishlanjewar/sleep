// lib/features/schedule/presentation/screens/remove_screen.dart
//
// The multi-step escape hatch for removing Sleep Lock.
//
// This screen is intentionally designed to be friction-heavy:
//   Step 1: Exact text confirmation (case-sensitive, no autocomplete, no paste UX)
//   Step 2: Final confirmation dialog
//   Step 3: Device Owner clearance + instructions for ADB uninstall
//
// Design principle: The resistance must be enough to stop impulsive decisions
// at 2 AM, but possible when the user is genuinely committed.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../providers/schedule_provider.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/constants/app_constants.dart';

/// The escape hatch screen — guides the user through removing Device Owner status.
class RemoveScreen extends StatefulWidget {
  final ScheduleProvider provider;

  const RemoveScreen({super.key, required this.provider});

  @override
  State<RemoveScreen> createState() => _RemoveScreenState();
}

class _RemoveScreenState extends State<RemoveScreen> {
  final _controller     = TextEditingController();
  final _focusNode      = FocusNode();
  bool  _inputMatches   = false;
  bool  _isProcessing   = false;
  bool  _ownerCleared   = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onTextChanged);
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onTextChanged() {
    // Exact match, case-sensitive, no trim — as specified
    final matches = _controller.text == kRemovalConfirmationText;
    if (matches != _inputMatches) {
      setState(() => _inputMatches = matches);
    }
  }

  // ──────────────────────────────────────────────────────────────────────────
  // CONTINUE ACTION — called after both confirmations
  // ──────────────────────────────────────────────────────────────────────────

  Future<void> _executeClearance() async {
    setState(() => _isProcessing = true);

    try {
      // 1. Stop kiosk if active
      await widget.provider.disableSchedule();

      // 2. Clear Device Owner (irreversible)
      bool cleared = false;
      if (widget.provider.state.isDeviceOwner) {
        cleared = await widget.provider.platform.clearDeviceOwner();
      }

      setState(() {
        _isProcessing = false;
        _ownerCleared = cleared;
      });
    } catch (e) {
      setState(() => _isProcessing = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: AppTheme.dangerColor),
        );
      }
    }
  }

  Future<void> _showFinalConfirmation() async {
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor:  AppTheme.surfaceMid,
        shape:            RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Final Confirmation',
          style: GoogleFonts.inter(color: AppTheme.textPrimary, fontWeight: FontWeight.w800),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color:        AppTheme.dangerColor.withAlpha(20),
                borderRadius: BorderRadius.circular(10),
                border:       Border.all(color: AppTheme.dangerColor.withAlpha(80)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.warning_rounded, color: AppTheme.dangerColor, size: 18),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'This action will permanently disable Sleep Lock.',
                      style: TextStyle(color: AppTheme.dangerColor, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'You will lose all protection provided by Device Owner mode.\n\n'
              'Are you absolutely sure?',
              style: TextStyle(color: AppTheme.textSecondary, fontSize: 14),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancel', style: GoogleFonts.inter(color: AppTheme.textSecondary)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.dangerColor,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: Text('Continue', style: GoogleFonts.inter(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await _executeClearance();
    }
  }

  // ──────────────────────────────────────────────────────────────────────────
  // BUILD
  // ──────────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.surfaceDark,
      appBar: AppBar(
        title: const Text('Remove Sleep Lock'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: _ownerCleared
              ? _buildSuccessView()
              : _buildConfirmationView(),
        ),
      ),
    );
  }

  // ──────────────────────────────────────────────────────────────────────────
  // CONFIRMATION VIEW (before clearance)
  // ──────────────────────────────────────────────────────────────────────────

  Widget _buildConfirmationView() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Warning header
        Container(
          width:   double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color:        const Color(0xFF2A1010),
            borderRadius: BorderRadius.circular(16),
            border:       Border.all(color: AppTheme.dangerColor.withAlpha(80)),
          ),
          child: Column(
            children: [
              const Icon(Icons.shield_outlined, color: AppTheme.dangerColor, size: 40),
              const SizedBox(height: 12),
              Text(
                'Removing Sleep Lock',
                style: GoogleFonts.inter(
                  color:      AppTheme.dangerColor,
                  fontWeight: FontWeight.w800,
                  fontSize:   18,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Removing Sleep Lock will permanently disable your discipline system.',
                style:     TextStyle(color: AppTheme.textSecondary, fontSize: 13),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
        const SizedBox(height: 28),

        // Confirmation text field
        Text(
          'To continue, type exactly:',
          style: GoogleFonts.inter(
            color:      AppTheme.textSecondary,
            fontSize:   14,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 10),
        Container(
          width:   double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color:        AppTheme.surfaceMid,
            borderRadius: BorderRadius.circular(10),
            border:       Border.all(color: AppTheme.borderColor),
          ),
          child: Text(
            '"$kRemovalConfirmationText"',
            style: GoogleFonts.robotoMono(
              color:    AppTheme.textPrimary,
              fontSize: 12,
              height:   1.6,
            ),
          ),
        ),
        const SizedBox(height: 14),

        // Input field — no autocorrect, no autocomplete, no suggestions
        TextField(
          controller:          _controller,
          focusNode:           _focusNode,
          style:               GoogleFonts.robotoMono(
            color:    AppTheme.textPrimary,
            fontSize: 13,
          ),
          maxLines:            null,   // Allow text to wrap
          autocorrect:         false,  // No autocorrect
          enableSuggestions:   false,  // No suggestion bar
          keyboardType:        TextInputType.text,
          textInputAction:     TextInputAction.done,
          // Disallow paste to prevent copy-pasting the confirmation text
          inputFormatters: [
            _NoPasteFormatter(),
          ],
          decoration: InputDecoration(
            hintText:    'Type the exact phrase here…',
            suffixIcon:  _inputMatches
                ? const Icon(Icons.check_circle_rounded, color: Color(0xFF4ADE80))
                : const Icon(Icons.edit_rounded, color: AppTheme.textMuted, size: 18),
          ),
        ),
        const SizedBox(height: 28),

        // Continue button — only enabled when text matches exactly
        AnimatedOpacity(
          opacity:  _inputMatches ? 1.0 : 0.4,
          duration: const Duration(milliseconds: 200),
          child: ElevatedButton(
            onPressed: _inputMatches && !_isProcessing ? _showFinalConfirmation : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.dangerColor,
              disabledBackgroundColor: AppTheme.dangerColor,
            ),
            child: _isProcessing
                ? const SizedBox(
                    width:  20,
                    height: 20,
                    child:  CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                  )
                : const Text('Remove Sleep Lock'),
          ),
        ),
      ],
    );
  }

  // ──────────────────────────────────────────────────────────────────────────
  // SUCCESS VIEW (after clearance)
  // ──────────────────────────────────────────────────────────────────────────

  Widget _buildSuccessView() {
    const adbCommand =
        'adb shell dpm remove-active-admin '
        'com.example.sleep_less/.SleepLockAdminReceiver';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Success indicator
        Container(
          width:   double.infinity,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color:        const Color(0xFF0D2818),
            borderRadius: BorderRadius.circular(16),
            border:       Border.all(color: const Color(0xFF1E5C34)),
          ),
          child: Column(
            children: [
              const Icon(Icons.lock_open_rounded, color: Color(0xFF4ADE80), size: 44),
              const SizedBox(height: 12),
              Text(
                'Device Owner Cleared',
                style: GoogleFonts.inter(
                  color:      const Color(0xFF4ADE80),
                  fontWeight: FontWeight.w800,
                  fontSize:   18,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Sleep Lock privileges have been removed. '
                'You can now uninstall the app normally.',
                style:     TextStyle(color: AppTheme.textSecondary, fontSize: 13),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),

        // Important note about Android limitation
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color:        const Color(0xFF1A1000),
            borderRadius: BorderRadius.circular(12),
            border:       Border.all(color: const Color(0xFF7C5A00)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.info_outline_rounded, color: Color(0xFFF59E0B), size: 16),
                  SizedBox(width: 8),
                  Text(
                    'Android Security Note',
                    style: TextStyle(color: Color(0xFFF59E0B), fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                'Android does not permit an application to silently remove its own '
                'Device Owner status without user awareness. '
                'Device Owner has been cleared, but if the system shows that '
                'admin is still active, use the ADB command below.',
                style: TextStyle(color: AppTheme.textSecondary, fontSize: 12, height: 1.5),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // ADB command with copy button
        Text(
          'If needed — ADB removal command:',
          style: GoogleFonts.inter(color: AppTheme.textSecondary, fontSize: 13),
        ),
        const SizedBox(height: 8),
        Container(
          width:   double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color:        const Color(0xFF0A0A0A),
            borderRadius: BorderRadius.circular(10),
            border:       Border.all(color: AppTheme.borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.terminal_rounded, color: AppTheme.textMuted, size: 14),
                  const SizedBox(width: 6),
                  const Text('ADB Command', style: TextStyle(color: AppTheme.textMuted, fontSize: 11)),
                  const Spacer(),
                  GestureDetector(
                    onTap: () {
                      Clipboard.setData(const ClipboardData(text: adbCommand));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Copied to clipboard')),
                      );
                    },
                    child: const Row(
                      children: [
                        Icon(Icons.copy_rounded, color: AppTheme.accentPrimary, size: 14),
                        SizedBox(width: 4),
                        Text('Copy', style: TextStyle(color: AppTheme.accentPrimary, fontSize: 11)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                adbCommand,
                style: GoogleFonts.robotoMono(
                  color:    const Color(0xFF4ADE80),
                  fontSize: 11,
                  height:   1.6,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // Uninstall instructions
        _buildStep('1', 'Connect your phone via USB to a computer'),
        _buildStep('2', 'Run the ADB command above if admin is still active'),
        _buildStep('3', 'Go to Settings → Apps → Sleep Lock → Uninstall'),
        const SizedBox(height: 24),

        OutlinedButton(
          onPressed: () => Navigator.popUntil(context, (r) => r.isFirst),
          child: const Text('Return to App'),
        ),
      ],
    );
  }

  Widget _buildStep(String number, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 24, height: 24,
            decoration: BoxDecoration(
              color:        AppTheme.accentPrimary.withAlpha(30),
              shape:        BoxShape.circle,
              border:       Border.all(color: AppTheme.accentPrimary.withAlpha(100)),
            ),
            child: Center(
              child: Text(
                number,
                style: TextStyle(color: AppTheme.accentPrimary, fontSize: 11, fontWeight: FontWeight.w700),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13, height: 1.5))),
        ],
      ),
    );
  }
}

// ──────────────────────────────────────────────────────────────────────────────
// NO-PASTE INPUT FORMATTER
// ──────────────────────────────────────────────────────────────────────────────

/// Prevents the user from pasting text into the confirmation field.
/// They must type the confirmation phrase manually.
///
/// Implementation: compares new vs old text length. A paste inserts many
/// characters at once; typing inserts one at a time. We allow only insertions
/// of ≤1 character (single keystrokes or deletes).
class _NoPasteFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final added = newValue.text.length - oldValue.text.length;
    // Allow deletions (added < 0) and single-char insertions (added == 1)
    if (added > 1) {
      // This is a paste — reject it
      return oldValue;
    }
    return newValue;
  }
}


