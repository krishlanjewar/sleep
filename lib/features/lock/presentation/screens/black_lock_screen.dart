// lib/features/lock/presentation/screens/black_lock_screen.dart

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../schedule/presentation/providers/schedule_provider.dart';


class BlackLockScreen extends ConsumerWidget {
  final TimeOfDay? endTime;

  const BlackLockScreen({super.key, this.endTime});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(scheduleProvider);
    final notifier = ref.read(scheduleProvider.notifier);

    final endHour = endTime?.hour ?? state.endHour;
    final endMinute = endTime?.minute ?? state.endMinute;
    final formattedEndTime = _formatTime(endHour, endMinute);

    // Hide system UI status bars for full black immersion
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

    return PopScope(
      canPop: false, // Prevent physical/gesture back button from leaving lock screen
      child: Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: SizedBox.expand(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const SizedBox(height: 40),

                // Center Content
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      '🌙',
                      style: TextStyle(fontSize: 80),
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      'Sleep Time',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.0,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Phone locked until:\n$formattedEndTime',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 20,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      'Put your phone down and sleep.',
                      style: TextStyle(
                        color: Colors.white38,
                        fontSize: 14,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                ),

                // Emergency Call Action Button Only
                Padding(
                  padding: const EdgeInsets.only(bottom: 32.0),
                  child: Column(
                    children: [
                      ElevatedButton.icon(
                        onPressed: () => notifier.platform.openEmergencyDialer(),
                        icon: const Icon(Icons.phone_in_talk, color: Colors.white),
                        label: const Text(
                          'Emergency Call',
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red.shade900,
                          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextButton(
                        onPressed: () async {
                          await notifier.stopSleepLock();
                          if (context.mounted) {
                            Navigator.pushReplacementNamed(context, '/');
                          }
                        },
                        child: const Text(
                          'Dev Exit Test Lock',
                          style: TextStyle(color: Colors.white24, fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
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
