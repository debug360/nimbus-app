import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persistance locale clé-valeur (SharedPreferences) avec gestion d'erreurs
/// silencieuse pour ne jamais bloquer le rendu en production ou dans les tests.
class LocalStorage {
  LocalStorage._();
  static final LocalStorage instance = LocalStorage._();

  SharedPreferences? _prefs;
  bool _ready = false;

  bool get isReady => _ready;

  Future<void> init() async {
    try {
      _prefs = await SharedPreferences.getInstance();
      _ready = true;
    } catch (e) {
      debugPrint('LocalStorage.init ignored: $e');
      _prefs = null;
      _ready = false;
    }
  }

  /// Réinitialise la référence (utile pour les tests unitaires/widgets).
  @visibleForTesting
  void reset() {
    _prefs = null;
    _ready = false;
  }

  bool getBool(String key, {bool fallback = false}) =>
      _prefs?.getBool(key) ?? fallback;

  Future<void> setBool(String key, bool value) async {
    try {
      await _prefs?.setBool(key, value);
    } catch (e) {
      debugPrint('LocalStorage.setBool($key) failed: $e');
    }
  }

  String? getString(String key) => _prefs?.getString(key);

  Future<void> setString(String key, String value) async {
    try {
      await _prefs?.setString(key, value);
    } catch (e) {
      debugPrint('LocalStorage.setString($key) failed: $e');
    }
  }

  Map<String, dynamic>? getJson(String key) {
    final raw = _prefs?.getString(key);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (e) {
      debugPrint('LocalStorage.getJson($key) corrupted, ignoring: $e');
      return null;
    }
  }

  Future<void> setJson(String key, Map<String, dynamic> data) async {
    try {
      await _prefs?.setString(key, jsonEncode(data));
    } catch (e) {
      debugPrint('LocalStorage.setJson($key) failed: $e');
    }
  }

  Future<void> remove(String key) async {
    try {
      await _prefs?.remove(key);
    } catch (e) {
      debugPrint('LocalStorage.remove($key) failed: $e');
    }
  }

  Future<void> clear() async {
    try {
      await _prefs?.clear();
    } catch (e) {
      debugPrint('LocalStorage.clear failed: $e');
    }
  }
}
