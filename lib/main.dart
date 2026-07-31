// lib/main.dart
//
// Application entry point for Sleep Lock.
//
// Responsibilities:
//   1. Initialize Flutter bindings (required before async main body)
//   2. Compose the dependency graph (repository + platform service + provider)
//   3. Configure MaterialApp with the dark theme
//   4. Route to HomeScreen or LockScreen based on initial kiosk state
//
// Clean Architecture note:
//   main.dart is the composition root — the ONLY place where concrete
//   implementations are wired together. No other file imports the concrete
//   SharedPrefsScheduleRepository; everything else depends on abstractions.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/theme/app_theme.dart';
import 'core/services/platform_channel_service.dart';
import 'features/schedule/data/repositories/schedule_repository.dart';
import 'features/schedule/presentation/providers/schedule_provider.dart';
import 'features/schedule/presentation/screens/home_screen.dart';
import 'features/lock/presentation/screens/lock_screen.dart';

void main() async {
  // Required before any async work in main()
  WidgetsFlutterBinding.ensureInitialized();

  // Lock orientation to portrait — kiosk mode should not rotate
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  // Set system UI to transparent overlays (dark icons on transparent bar)
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor:         Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Colors.transparent,
    ),
  );

  // ── Dependency Composition Root ──────────────────────────────────────────
  //
  // Wire concrete implementations to their abstractions here.
  // This is the ONLY place in the app where concrete types appear.
  //
  final repository      = const SharedPrefsScheduleRepository();
  final platformService = PlatformChannelService();

  final scheduleProvider = ScheduleProvider(
    repository: repository,
    platform:   platformService,
  );

  runApp(SleepLockApp(provider: scheduleProvider));
}

/// Root application widget.
///
/// Keeps the provider alive for the entire app lifecycle by holding it as
/// a constructor argument (the widget is never rebuilt in production code paths).
class SleepLockApp extends StatelessWidget {
  final ScheduleProvider provider;

  const SleepLockApp({super.key, required this.provider});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title:            'Sleep Lock',
      debugShowCheckedModeBanner: false,
      theme:            AppTheme.darkTheme,

      // ── Route Map ────────────────────────────────────────────────────────
      //
      // Named routes let LockScreen navigate back to '/' on schedule end
      // without needing a BuildContext reference chain.
      //
      routes: {
        '/': (context) => HomeScreen(provider: provider),
        '/lock': (context) {
          // Lock screen reads its params from the provider state
          final state = provider.state;
          return LockScreen(
            endTime:  state.schedule.endTime,
            provider: provider,
          );
        },
      },

      // Start on home screen; provider.initialize() determines actual state
      initialRoute: '/',
    );
  }
}
