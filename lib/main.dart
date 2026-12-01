import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'data.dart';
import 'hosting.dart';
import 'screens/auth.dart';
import 'screens/onboarding.dart';
import 'screens/shell.dart';
import 'security.dart';
import 'storage.dart';
import 'theme.dart';

const _kOnboardingSeenKey = 'nimbus_onboarding_seen';

/// Contrôleur global permettant de relancer l'onboarding depuis le profil.
final ValueNotifier<bool> onboardingSeen = ValueNotifier<bool>(false);

Future<void> markOnboardingSeen(bool seen) async {
  onboardingSeen.value = seen;
  await LocalStorage.instance.setBool(_kOnboardingSeenKey, seen);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Gestion d'erreurs globale en production : évite les écrans rouges bruts.
  FlutterError.onError = (FlutterErrorDetails details) {
    FlutterError.presentError(details);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    debugPrint('Erreur non interceptée : $error\n$stack');
    return true;
  };
  ErrorWidget.builder = (FlutterErrorDetails details) {
    if (kDebugMode) return ErrorWidget(details.exception);
    return const _ProductionErrorFallback();
  };

  await LocalStorage.instance.init();
  await SecurityVault.instance.init();
  loadSavedTheme();
  Hosting.instance.load();
  AppState.instance.load();
  onboardingSeen.value =
      LocalStorage.instance.getBool(_kOnboardingSeenKey, fallback: false);

  runApp(const MonPlayStoreApp());
}

/// Nimbus — console mobile d'hébergement sécurisée et catalogue d'applications.
class MonPlayStoreApp extends StatefulWidget {
  const MonPlayStoreApp({super.key});

  @override
  State<MonPlayStoreApp> createState() => _MonPlayStoreAppState();
}

class _MonPlayStoreAppState extends State<MonPlayStoreApp>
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
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      SecurityVault.instance.onAppBackgrounded();
    } else if (state == AppLifecycleState.resumed) {
      SecurityVault.instance.onAppResumed();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeController,
      builder: (context, mode, _) {
        final platformBrightness =
            PlatformDispatcher.instance.platformBrightness;
        final dark = mode == ThemeMode.dark ||
            (mode == ThemeMode.system && platformBrightness == Brightness.dark);

        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness:
                dark ? Brightness.light : Brightness.dark,
            statusBarBrightness: dark ? Brightness.dark : Brightness.light,
            systemNavigationBarColor:
                dark ? const Color(0xFF101015) : Colors.white,
            systemNavigationBarIconBrightness:
                dark ? Brightness.light : Brightness.dark,
          ),
          child: MaterialApp(
            title: 'Nimbus',
            debugShowCheckedModeBanner: false,
            locale: const Locale('fr', 'FR'),
            supportedLocales: const [
              Locale('fr', 'FR'),
              Locale('en', 'US'),
            ],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            theme: buildTheme(Brightness.light),
            darkTheme: buildTheme(Brightness.dark),
            themeMode: mode,
            home: ValueListenableBuilder<bool>(
              valueListenable: onboardingSeen,
              builder: (context, seen, _) {
                if (!seen) {
                  return OnboardingScreen(
                    onDone: () => markOnboardingSeen(true),
                  );
                }
                return ListenableBuilder(
                  listenable: SecurityVault.instance,
                  builder: (context, _) => SecurityVault.instance.isUnlocked
                      ? const Shell()
                      : const AuthScreen(),
                );
              },
            ),
          ),
        );
      },
    );
  }
}

class _ProductionErrorFallback extends StatelessWidget {
  const _ProductionErrorFallback();

  @override
  Widget build(BuildContext context) {
    return const Material(
      color: Color(0xFFF3F3F8),
      child: Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.cloud_off_rounded, size: 44, color: kBrand),
              SizedBox(height: 12),
              Text(
                'Une erreur inattendue est survenue',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              SizedBox(height: 6),
              Text(
                'Redémarrez l\'écran ou revenez en arrière.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: Colors.black54),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
