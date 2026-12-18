import 'dart:async';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/security/app_providers.dart';
import 'core/theme/app_theme.dart';
import 'features/dashboard/home_shell.dart';
import 'features/lock/lock_screen.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'l10n/app_localizations.dart';
import 'widgets/glass_card/glass_card.dart';

/// Global key so any feature can show a SnackBar without a BuildContext.
/// Usage: `appMessengerKey.currentState?.showSnackBar(...)`
final GlobalKey<ScaffoldMessengerState> appMessengerKey =
    GlobalKey<ScaffoldMessengerState>();

void main() {
  runZonedGuarded<Future<void>>(
    () async {
      WidgetsFlutterBinding.ensureInitialized();
      _configureErrorHandling();
      await _configureSystemUi();
      runApp(const ProviderScope(child: SaakhBahiApp()));
    },
    (Object error, StackTrace stack) {
      // Global uncaught async error boundary (offline, zero external crash reporting).
      _logSafely(error);
    },
  );
}

/// Centralised, privacy-safe error handling.
/// Never logs PII, database payloads or stack traces with user data.
void _configureErrorHandling() {
  FlutterError.onError = (FlutterErrorDetails details) {
    if (kDebugMode) {
      FlutterError.presentError(details);
    }
    _logSafely(details.exception);
  };

  // Catches errors that escape the Flutter framework (platform channels etc.).
  WidgetsBinding.instance.platformDispatcher.onError =
      (Object error, StackTrace stack) {
    _logSafely(error);
    return true;
  };

  // In release builds show a friendly screen instead of the red/grey error box.
  if (!kDebugMode) {
    ErrorWidget.builder = (FlutterErrorDetails details) =>
        const _FriendlyErrorWidget();
  }
}

void _logSafely(Object error) {
  if (kDebugMode) {
    debugPrint('Unhandled error: ${error.runtimeType}');
  }
}

Future<void> _configureSystemUi() async {
  try {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  } catch (e) {
    _logSafely(e);
  }
}

class SaakhBahiApp extends ConsumerStatefulWidget {
  const SaakhBahiApp({super.key});

  @override
  ConsumerState<SaakhBahiApp> createState() => _SaakhBahiAppState();
}

class _SaakhBahiAppState extends ConsumerState<SaakhBahiApp>
    with WidgetsBindingObserver {
  /// When true, an opaque cover hides the app content. This keeps balances and
  /// entries out of the recent-apps / app-switcher preview.
  final ValueNotifier<bool> _privacyShield = ValueNotifier<bool>(false);

  /// Makes sure background/resume callbacks always come in matching pairs.
  bool _inBackground = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _privacyShield.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
        // App switcher / system dialogs: hide content, but do not lock yet.
        _privacyShield.value = true;
      case AppLifecycleState.paused:
        _privacyShield.value = true;
        if (!_inBackground) {
          _inBackground = true;
          ref.read(appGateProvider.notifier).onAppBackgrounded();
        }
      case AppLifecycleState.resumed:
        _privacyShield.value = false;
        if (_inBackground) {
          _inBackground = false;
          ref.read(appGateProvider.notifier).onAppResumed();
        }
      case AppLifecycleState.detached:
        break;
    }
  }

  Widget _screenFor(AppGateStatus status) {
    final Widget screen = switch (status) {
      AppGateStatus.loading => const Scaffold(
          body: GradientScaffoldBackground(
            child: Center(
              child: CircularProgressIndicator(
                semanticsLabel: 'Loading',
              ),
            ),
          ),
        ),
      AppGateStatus.onboarding => const OnboardingScreen(),
      AppGateStatus.locked => const LockScreen(),
      AppGateStatus.unlocked => const HomeShell(),
    };
    return KeyedSubtree(key: ValueKey<AppGateStatus>(status), child: screen);
  }

  @override
  Widget build(BuildContext context) {
    // `select` rebuilds the app only when the specific value changes.
    final locale = ref.watch(appPreferencesProvider.select((p) => p.locale));
    final themeMode =
        ref.watch(appPreferencesProvider.select((p) => p.themeMode));
    final status = ref.watch(appGateProvider.select((g) => g.status));

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: appMessengerKey,
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      locale: locale,
      supportedLocales: const [Locale('hi'), Locale('en')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      localeResolutionCallback: (deviceLocale, supportedLocales) {
        if (deviceLocale != null) {
          for (final supported in supportedLocales) {
            if (supported.languageCode == deviceLocale.languageCode) {
              return supported;
            }
          }
        }
        return const Locale('hi');
      },
      scrollBehavior: const _AppScrollBehavior(),
      theme: AppTheme.lightTheme(),
      darkTheme: AppTheme.darkTheme(),
      themeMode: themeMode,
      builder: (context, child) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final overlayStyle = SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
          statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
          systemNavigationBarColor: Colors.transparent,
          systemNavigationBarDividerColor: Colors.transparent,
          systemNavigationBarIconBrightness:
              isDark ? Brightness.light : Brightness.dark,
          systemNavigationBarContrastEnforced: false,
        );

        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: overlayStyle,
          // Keeps the layout intact for very small / very large system fonts.
          child: MediaQuery.withClampedTextScaling(
            minScaleFactor: 0.85,
            maxScaleFactor: 1.3,
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              // Tap on empty space closes the keyboard.
              onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  child ?? const SizedBox.shrink(),
                  ValueListenableBuilder<bool>(
                    valueListenable: _privacyShield,
                    builder: (context, shielded, _) => shielded
                        ? const _PrivacyShield()
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          ),
        );
      },
      home: AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        switchInCurve: Curves.easeOut,
        switchOutCurve: Curves.easeIn,
        layoutBuilder: (currentChild, previousChildren) => Stack(
          fit: StackFit.expand,
          children: <Widget>[
            ...previousChildren,
            if (currentChild != null) currentChild,
          ],
        ),
        child: _screenFor(status),
      ),
    );
  }
}

/// Mouse, touch, stylus and trackpad can all drag-scroll (web / desktop / tablets).
class _AppScrollBehavior extends MaterialScrollBehavior {
  const _AppScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.stylus,
        PointerDeviceKind.trackpad,
      };
}

/// Opaque cover shown while the app is not in the foreground.
class _PrivacyShield extends StatelessWidget {
  const _PrivacyShield();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ColoredBox(
      color: scheme.surface,
      child: Center(
        child: Icon(Icons.lock_rounded, size: 56, color: scheme.primary),
      ),
    );
  }
}

/// Release-mode replacement for Flutter's default error widget.
/// Uses hard-coded bilingual text because localisation may not be available
/// when a widget fails to build.
class _FriendlyErrorWidget extends StatelessWidget {
  const _FriendlyErrorWidget();

  @override
  Widget build(BuildContext context) {
    return const Directionality(
      textDirection: TextDirection.ltr,
      child: ColoredBox(
        color: Color(0xFFF5F5F5),
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.error_outline_rounded,
                    size: 48, color: Color(0xFF9E9E9E)),
                SizedBox(height: 12),
                Text(
                  'कुछ गड़बड़ हो गई\nSomething went wrong',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 16,
                    color: Color(0xFF424242),
                    decoration: TextDecoration.none,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
