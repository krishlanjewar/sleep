// lib/features/lock/presentation/screens/lock_screen.dart

import 'package:flutter/material.dart';
import 'black_lock_screen.dart';

class LockScreen extends StatelessWidget {
  final TimeOfDay? endTime;
  final dynamic provider;

  const LockScreen({
    super.key,
    this.endTime,
    this.provider,
  });

  @override
  Widget build(BuildContext context) {
    return BlackLockScreen(endTime: endTime);
  }
}
