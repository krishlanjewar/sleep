// lib/features/onboarding/presentation/screens/onboarding_screen.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../schedule/presentation/providers/schedule_provider.dart';


class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  int _currentStep = 0;
  TimeOfDay _startTime = const TimeOfDay(hour: 22, minute: 30);
  TimeOfDay _endTime = const TimeOfDay(hour: 0, minute: 30);

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(scheduleProvider);
    final notifier = ref.read(scheduleProvider.notifier);

    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      appBar: AppBar(
        title: const Text('Setup Sleep Lock'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            children: [
              // Progress Indicator
              LinearProgressIndicator(
                value: (_currentStep + 1) / 5,
                backgroundColor: const Color(0xFF1E293B),
                valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF6366F1)),
              ),
              const SizedBox(height: 32),

              Expanded(
                child: SingleChildScrollView(
                  child: _buildStepContent(state, notifier),
                ),
              ),

              // Navigation Buttons
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (_currentStep > 0)
                    TextButton(
                      onPressed: () => setState(() => _currentStep--),
                      child: const Text('Back', style: TextStyle(color: Colors.white70)),
                    )
                  else
                    const SizedBox.shrink(),
                  ElevatedButton(
                    onPressed: () async {
                      if (_currentStep < 4) {
                        setState(() => _currentStep++);
                      } else {
                        await notifier.updateSchedule(_startTime, _endTime);
                        if (context.mounted) {
                          Navigator.pushReplacementNamed(context, '/');
                        }
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF6366F1),
                      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: Text(
                      _currentStep == 4 ? 'Finish' : 'Continue',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStepContent(dynamic state, ScheduleNotifier notifier) {
    switch (_currentStep) {
      case 0:
        return _buildStepCard(
          icon: '🌙',
          title: 'SLEEP LOCK',
          subtitle: 'Protect your sleep by making your phone unavailable during your chosen sleep period.',
          action: const Text(
            'Tap Continue to configure permissions and schedule.',
            style: TextStyle(color: Colors.white54, fontSize: 14),
          ),
        );

      case 1:
        return _buildStepCard(
          icon: '🛡️',
          title: 'STEP 1: Device Administrator',
          subtitle: 'Sleep Lock needs Device Administrator permission to lock your phone at the scheduled time.',
          action: Column(
            children: [
              ElevatedButton.icon(
                onPressed: () => notifier.requestDeviceAdmin(),
                icon: Icon(state.isDeviceAdminActive ? Icons.check_circle : Icons.shield),
                label: Text(state.isDeviceAdminActive ? 'Device Admin Enabled' : 'Enable Device Admin'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: state.isDeviceAdminActive ? Colors.green : const Color(0xFF4F46E5),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                state.isDeviceAdminActive ? '✓ Permission Granted' : 'Required to trigger screen lock',
                style: TextStyle(color: state.isDeviceAdminActive ? Colors.greenAccent : Colors.amberAccent),
              ),
            ],
          ),
        );

      case 2:
        return _buildStepCard(
          icon: '⏰',
          title: 'STEP 2: Exact Alarms',
          subtitle: 'Exact alarms allow Sleep Lock to activate precisely at your chosen sleep time without running in the background continuous battery draining loop.',
          action: Column(
            children: [
              ElevatedButton.icon(
                onPressed: () => notifier.openExactAlarmSettings(),
                icon: Icon(state.isExactAlarmAllowed ? Icons.check_circle : Icons.alarm_add),
                label: Text(state.isExactAlarmAllowed ? 'Exact Alarms Allowed' : 'Enable Exact Alarms'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: state.isExactAlarmAllowed ? Colors.green : const Color(0xFF4F46E5),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                state.isExactAlarmAllowed ? '✓ Permission Granted' : 'Required for Android 12+',
                style: TextStyle(color: state.isExactAlarmAllowed ? Colors.greenAccent : Colors.amberAccent),
              ),
            ],
          ),
        );

      case 3:
        return _buildStepCard(
          icon: '👁️',
          title: 'STEP 3: Accessibility',
          subtitle: 'This is optional and is used only to detect when you leave Sleep Lock during sleep hours to restore the black screen.',
          action: Column(
            children: [
              ElevatedButton.icon(
                onPressed: () => notifier.openAccessibilitySettings(),
                icon: Icon(state.isAccessibilityEnabled ? Icons.check_circle : Icons.accessibility_new),
                label: Text(state.isAccessibilityEnabled ? 'Accessibility Enabled' : 'Enable Accessibility (Optional)'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: state.isAccessibilityEnabled ? Colors.green : const Color(0xFF334155),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                state.isAccessibilityEnabled ? '✓ Enabled' : 'Optional protection enhancement',
                style: const TextStyle(color: Colors.white54),
              ),
            ],
          ),
        );

      case 4:
        return _buildStepCard(
          icon: '🕒',
          title: 'STEP 4: Set Sleep Schedule',
          subtitle: 'Choose when your sleep period starts and ends.',
          action: Column(
            children: [
              ListTile(
                title: const Text('Start Time', style: TextStyle(color: Colors.white)),
                trailing: TextButton(
                  onPressed: () async {
                    final picked = await showTimePicker(context: context, initialTime: _startTime);
                    if (picked != null) setState(() => _startTime = picked);
                  },
                  child: Text(_startTime.format(context), style: const TextStyle(fontSize: 18, color: Colors.indigoAccent)),
                ),
              ),
              const Divider(color: Colors.white24),
              ListTile(
                title: const Text('End Time', style: TextStyle(color: Colors.white)),
                trailing: TextButton(
                  onPressed: () async {
                    final picked = await showTimePicker(context: context, initialTime: _endTime);
                    if (picked != null) setState(() => _endTime = picked);
                  },
                  child: Text(_endTime.format(context), style: const TextStyle(fontSize: 18, color: Colors.indigoAccent)),
                ),
              ),
            ],
          ),
        );

      default:
        return const SizedBox.shrink();
    }
  }

  Widget _buildStepCard({
    required String icon,
    required String title,
    required String subtitle,
    required Widget action,
  }) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        children: [
          Text(icon, style: const TextStyle(fontSize: 48)),
          const SizedBox(height: 16),
          Text(
            title,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          Text(
            subtitle,
            style: const TextStyle(fontSize: 14, color: Colors.white70, height: 1.5),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          action,
        ],
      ),
    );
  }
}
