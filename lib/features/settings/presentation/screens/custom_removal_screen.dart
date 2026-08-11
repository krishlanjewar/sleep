import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../schedule/presentation/providers/schedule_provider.dart';

class CustomRemovalScreen extends ConsumerStatefulWidget {
  const CustomRemovalScreen({super.key});

  @override
  ConsumerState<CustomRemovalScreen> createState() => _CustomRemovalScreenState();
}

class _CustomRemovalScreenState extends ConsumerState<CustomRemovalScreen> {
  final TextEditingController _textController = TextEditingController();
  static const String _requiredString =
      'I understand removing Sleep Lock will disable my discipline system.';

  bool _isMatch = false;

  @override
  void initState() {
    super.initState();
    _textController.addListener(_validateInput);
  }

  void _validateInput() {
    setState(() {
      _isMatch = _textController.text.trim() == _requiredString;
    });
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final notifier = ref.read(scheduleProvider.notifier);

    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      appBar: AppBar(
        title: const Text('Remove Sleep Lock'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Warning Banner
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.red.shade900.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.redAccent.withValues(alpha: 0.5)),
                ),

                child: const Row(
                  children: [
                    Icon(Icons.warning_amber_rounded, color: Colors.redAccent, size: 36),
                    SizedBox(width: 16),
                    Expanded(
                      child: Text(
                        'Removing Sleep Lock will disable your sleep protection.',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 28),

              const Text(
                'To continue, type the exact phrase below:',
                style: TextStyle(color: Colors.white70, fontSize: 14),
              ),

              const SizedBox(height: 12),

              // Required Target Text Display
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E293B),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white12),
                ),
                child: SelectableText(
                  _requiredString,
                  enableInteractiveSelection: false, // Prevent simple copying
                  style: const TextStyle(
                    color: Colors.amberAccent,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    fontFamily: 'monospace',
                    height: 1.4,
                  ),
                ),
              ),

              const SizedBox(height: 24),

              // User Input Field
              TextField(
                controller: _textController,
                autofocus: true,
                autocorrect: false,
                enableSuggestions: false,
                enableInteractiveSelection: false, // Disable paste
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  labelText: 'Type verification phrase',
                  labelStyle: const TextStyle(color: Colors.white54),
                  filled: true,
                  fillColor: const Color(0xFF1E293B),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(
                      color: _isMatch ? Colors.greenAccent : Colors.redAccent,
                      width: 2,
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Colors.white24),
                  ),
                ),
              ),

              const SizedBox(height: 12),

              Row(
                children: [
                  Icon(
                    _isMatch ? Icons.check_circle : Icons.cancel,
                    color: _isMatch ? Colors.greenAccent : Colors.white38,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _isMatch ? 'Exact match confirmed' : 'Case-sensitive exact match required',
                    style: TextStyle(
                      color: _isMatch ? Colors.greenAccent : Colors.white54,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 36),

              // Action Button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isMatch ? () => _showFinalConfirmation(context, notifier) : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red.shade700,
                    disabledBackgroundColor: Colors.red.shade900.withValues(alpha: 0.3),

                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text(
                    'Proceed to Removal',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showFinalConfirmation(BuildContext context, ScheduleNotifier notifier) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1E293B),
          title: const Text(
            'FINAL CONFIRMATION',
            style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold),
          ),
          content: const Text(
            'Are you sure you want to remove Sleep Lock?\n\nThis will cancel your sleep schedule alarms and direct you to deactivate Device Administrator privileges in Android Settings.',
            style: TextStyle(color: Colors.white70),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('CANCEL', style: TextStyle(color: Colors.white70)),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(dialogContext); // Close dialog
                await notifier.stopSleepLock();
                await notifier.platform.openDeviceAdminSettings();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Please deactivate Device Administrator to allow app uninstallation.'),
                      duration: Duration(seconds: 5),
                    ),
                  );
                  Navigator.pushReplacementNamed(context, '/');
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red.shade800),
              child: const Text('CONTINUE', style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );
  }
}
