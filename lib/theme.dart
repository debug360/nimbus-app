import 'package:flutter/material.dart';

import 'storage.dart';

/// Jetons de design — appliquent les règles des skills d'Emil Kowalski
/// (emilkowalski/skills) :
///  • ease-out fort pour tout ce qui entre/réagit (jamais ease-in)
///  • durées d'UI < 300 ms, feedback de pression 100-160 ms
///  • aucune entrée depuis scale(0) : on part de 0.95 + opacité
///  • on n'anime que transform + opacité
abstract final class E {
  /// cubic-bezier(0.23, 1, 0.32, 1) — le "vrai" ease-out.
  static const Cubic out = Cubic(0.23, 1, 0.32, 1);
  /// cubic-bezier(0.77, 0, 0.175, 1) — mouvement à l'écran.
  static const Cubic inOut = Cubic(0.77, 0, 0.175, 1);
}

abstract final class D {
  static const press = Duration(milliseconds: 130);
  static const ui = Duration(milliseconds: 220);
  static const enter = Duration(milliseconds: 300);
  static const sheet = Duration(milliseconds: 380);
}

const kBrand = Color(0xFF6C4CF1);
const kBrandDeep = Color(0xFF4C1FD1);
const kCyan = Color(0xFF22D3EE);
const kGreen = Color(0xFF22C55E);
const kAmber = Color(0xFFF59E0B);
const kRed = Color(0xFFEF4444);

const _kThemeKey = 'nimbus_theme_mode';

/// Thème global persistant piloté depuis le profil.
final ValueNotifier<ThemeMode> themeController = ValueNotifier(ThemeMode.light);

/// Charge le thème sauvegardé au démarrage.
void loadSavedTheme() {
  final saved = LocalStorage.instance.getString(_kThemeKey);
  themeController.value = switch (saved) {
    'dark' => ThemeMode.dark,
    'system' => ThemeMode.system,
    _ => ThemeMode.light,
  };
}

/// Met à jour et persiste le mode de thème.
void setThemeMode(ThemeMode mode) {
  themeController.value = mode;
  final name = switch (mode) {
    ThemeMode.dark => 'dark',
    ThemeMode.system => 'system',
    ThemeMode.light => 'light',
  };
  LocalStorage.instance.setString(_kThemeKey, name);
}

ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme = ColorScheme.fromSeed(seedColor: kBrand, brightness: brightness);
  final bg = dark ? const Color(0xFF0A0A0E) : const Color(0xFFF3F3F8);
  final base = ThemeData(brightness: brightness, useMaterial3: true);

  // Les couleurs doivent être explicites : sans elles, le texte est peint
  // en blanc, donc invisible sur un fond clair.
  final onSurface = scheme.onSurface;
  final muted = scheme.onSurfaceVariant;

  return base.copyWith(
    colorScheme: scheme,
    scaffoldBackgroundColor: bg,
    textTheme: base.textTheme.copyWith(
      headlineSmall: TextStyle(
        color: onSurface,
        fontSize: 27,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.7,
        height: 1.15,
      ),
      titleLarge: TextStyle(
        color: onSurface,
        fontSize: 21,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.4,
      ),
      titleMedium: TextStyle(
        color: onSurface,
        fontSize: 16,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
      ),
      titleSmall: TextStyle(
          color: onSurface, fontSize: 14, fontWeight: FontWeight.w600),
      bodyMedium: TextStyle(color: onSurface, fontSize: 14.5, height: 1.45),
      bodySmall: TextStyle(color: muted, fontSize: 12.5, height: 1.4),
      labelLarge: TextStyle(
        color: onSurface,
        fontSize: 15,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.1,
      ),
      labelMedium: TextStyle(
          color: onSurface, fontSize: 12.5, fontWeight: FontWeight.w600),
      labelSmall:
          TextStyle(color: muted, fontSize: 11.5, fontWeight: FontWeight.w600),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: bg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: dark ? const Color(0xFF101015) : Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      height: 66,
      indicatorColor: scheme.primaryContainer,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontSize: 11.5,
          color: states.contains(WidgetState.selected)
              ? scheme.onSurface
              : scheme.onSurfaceVariant,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
        ),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
      ),
    ),
  );
}

/// Surface "carte" selon le mode.
Color cardColor(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFF16161C)
        : Colors.white;

Color subtleText(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
        ? Colors.white54
        : Colors.black45;
