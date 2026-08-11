// lib/features/schedule/presentation/screens/home_screen.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/schedule_provider.dart';


class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(scheduleProvider);
    final notifier = ref.read(scheduleProvider.notifier);

    final startStr = _formatTime(state.startHour, state.startMinute);
    final endStr = _formatTime(state.endHour, state.endMinute);

    final isProtectionActive = state.isDeviceAdminActive && state.isSleepActive;

    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      appBar: AppBar(
        title: const Text('🌙 Sleep Lock', style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            tooltip: 'Settings / Removal',
            onPressed: () => Navigator.pushNamed(context, '/settings'),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Schedule & Status Card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: isProtectionActive
                        ? [const Color(0xFF059669), const Color(0xFF10B981)]
                        : [const Color(0xFF1E1B4B), const Color(0xFF312E81)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: isProtectionActive
                          ? Colors.green.withValues(alpha: 0.3)
                          : Colors.indigo.withValues(alpha: 0.3),

                      blurRadius: 15,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          "Today's Schedule",
                          style: TextStyle(color: Colors.white70, fontSize: 14, fontWeight: FontWeight.w500),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: isProtectionActive ? Colors.green.shade800 : Colors.indigo.shade900,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            isProtectionActive ? '● Protection Active' : '○ Protection Inactive',
                            style: TextStyle(
                              color: isProtectionActive ? Colors.greenAccent : Colors.white70,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      '$startStr → $endStr',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      isProtectionActive
                          ? 'Phone will lock at $startStr and release at $endStr.'
                          : 'Schedule configured. Awaiting sleep time.',
                      style: const TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Permissions Checklist
              const Text(
                'System Status Checklist',
                style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),

              _buildCheckTile(
                title: 'Device Admin',
                isEnabled: state.isDeviceAdminActive,
                onTap: () => notifier.requestDeviceAdmin(),
              ),
              _buildCheckTile(
                title: 'Exact Alarm',
                isEnabled: state.isExactAlarmAllowed,
                onTap: () => notifier.openExactAlarmSettings(),
              ),
              _buildCheckTile(
                title: 'Accessibility (Optional)',
                isEnabled: state.isAccessibilityEnabled,
                onTap: () => notifier.openAccessibilitySettings(),
              ),
              _buildCheckTile(
                title: 'Schedule Configured',
                isEnabled: true,
                onTap: () {},
              ),

              const SizedBox(height: 28),

              // Developer & Test Mode Actions
              const Text(
                'Testing & Development',
                style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),

              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () async {
                        final success = await notifier.lockNowTest();
                        if (!success && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Device Admin not enabled!')),
                          );
                        }
                      },
                      icon: const Icon(Icons.lock, color: Colors.white),
                      label: const Text('Test Lock Now', style: TextStyle(color: Colors.white)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF4F46E5),
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () async {
                        await notifier.startSleepLockTest();
                        if (context.mounted) {
                          Navigator.pushNamed(context, '/lock');
                        }
                      },
                      icon: const Icon(Icons.nightlight_round, color: Colors.white),
                      label: const Text('Test Sleep Lock', style: TextStyle(color: Colors.white)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF7C3AED),
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => Navigator.pushNamed(context, '/onboarding'),
                  icon: const Icon(Icons.edit_calendar, color: Colors.indigoAccent),
                  label: const Text('Edit Sleep Schedule', style: TextStyle(color: Colors.indigoAccent)),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    side: const BorderSide(color: Colors.indigoAccent),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCheckTile({
    required String title,
    required bool isEnabled,
    required VoidCallback onTap,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white12),
      ),
      child: ListTile(
        title: Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500)),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              isEnabled ? '✓ Enabled' : '✕ Disabled',
              style: TextStyle(
                color: isEnabled ? Colors.greenAccent : Colors.redAccent,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(width: 8),
            const Icon(Icons.chevron_right, color: Colors.white38),
          ],
        ),
        onTap: onTap,
      ),
    );
  }

  String _formatTime(int hour, int minute) {
    final timeOfDay = TimeOfDay(hour: hour, minute: minute);
    final h = timeOfDay.hourOfPeriod == 0 ? 12 : timeOfDay.hourOfPeriod;
    final m = timeOfDay.minute.toString().padLeft(2, '0');
    final period = timeOfDay.period == DayPeriod.am ? 'AM' : 'PM';
    return '$h:$m $period';
  }
}
