import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/security/app_providers.dart';
import 'core/theme/app_theme.dart';
import 'features/dashboard/home_shell.dart';
import 'features/lock/lock_screen.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'l10n/app_localizations.dart';
import 'widgets/glass_card/glass_card.dart';

void main() {
  runZonedGuarded(
    () {
      WidgetsFlutterBinding.ensureInitialized();
      FlutterError.onError = (FlutterErrorDetails details) {
        // Never log PII or database payloads; only keep safe error handling.
        FlutterError.presentError(details);
      };
      runApp(const ProviderScope(child: SaakhBahiApp()));
    },
    (Object error, StackTrace stack) {
      // Global uncaught async error boundary (offline, zero external crash reporting).
    },
  );
}

class SaakhBahiApp extends ConsumerStatefulWidget {
  const SaakhBahiApp({super.key});

  @override
  ConsumerState<SaakhBahiApp> createState() => _SaakhBahiAppState();
}

class _SaakhBahiAppState extends ConsumerState<SaakhBahiApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final gateNotifier = ref.read(appGateProvider.notifier);
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      gateNotifier.onAppBackgrounded();
    } else if (state == AppLifecycleState.resumed) {
      gateNotifier.onAppResumed();
    }
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(appPreferencesProvider);
    final gate = ref.watch(appGateProvider);

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      locale: prefs.locale,
      supportedLocales: const [Locale('hi'), Locale('en')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: AppTheme.lightTheme(),
      darkTheme: AppTheme.darkTheme(),
      themeMode: prefs.themeMode,
      home: switch (gate.status) {
        AppGateStatus.loading => const Scaffold(
            body: GradientScaffoldBackground(
              child: Center(child: CircularProgressIndicator()),
            ),
          ),
        AppGateStatus.onboarding => const OnboardingScreen(),
        AppGateStatus.locked => const LockScreen(),
        AppGateStatus.unlocked => const HomeShell(),
      },
    );
  }
}
