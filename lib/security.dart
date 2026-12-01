import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'storage.dart';

// ---------------------------------------------------------------------------
// PRIMITIVES CRYPTOGRAPHIQUES (PBKDF2-HMAC-SHA256, TOTP RFC 6238, BASE32)
// ---------------------------------------------------------------------------

/// Évaluation de robustesse d'un mot de passe.
class PasswordPolicy {
  final bool hasMinLength;
  final bool hasUpper;
  final bool hasLower;
  final bool hasDigit;
  final bool hasSymbol;

  const PasswordPolicy({
    required this.hasMinLength,
    required this.hasUpper,
    required this.hasLower,
    required this.hasDigit,
    required this.hasSymbol,
  });

  factory PasswordPolicy.evaluate(String password) => PasswordPolicy(
        hasMinLength: password.length >= 8,
        hasUpper: RegExp(r'[A-Z]').hasMatch(password),
        hasLower: RegExp(r'[a-z]').hasMatch(password),
        hasDigit: RegExp(r'[0-9]').hasMatch(password),
        hasSymbol: RegExp(r'[^A-Za-z0-9]').hasMatch(password),
      );

  /// Score de 0 à 4.
  int get score {
    var s = 0;
    if (hasMinLength) s++;
    if (hasUpper && hasLower) s++;
    if (hasDigit) s++;
    if (hasSymbol) s++;
    return s;
  }

  /// Politique stricte : au moins 8 caractères + 3 critères sur 4 (dont chiffre et lettres).
  bool get isValid =>
      hasMinLength && hasUpper && hasLower && hasDigit && score >= 3;

  String get label => switch (score) {
        0 || 1 => 'Faible',
        2 => 'Moyen',
        3 => 'Fort',
        _ => 'Acier',
      };
}

/// PBKDF2-HMAC-SHA256 (RFC 2898) — dérivation résistante au brute-force.
Uint8List pbkdf2Sha256({
  required String password,
  required Uint8List salt,
  int iterations = 20000,
  int dkLen = 32,
}) {
  final passBytes = utf8.encode(password);
  final hmac = Hmac(sha256, passBytes);
  const hashLen = 32;
  final blockCount = (dkLen / hashLen).ceil();
  final output = Uint8List(blockCount * hashLen);

  for (var block = 1; block <= blockCount; block++) {
    final blockInput = Uint8List(salt.length + 4)
      ..setRange(0, salt.length, salt)
      ..[salt.length] = (block >> 24) & 0xff
      ..[salt.length + 1] = (block >> 16) & 0xff
      ..[salt.length + 2] = (block >> 8) & 0xff
      ..[salt.length + 3] = block & 0xff;

    var u = Uint8List.fromList(hmac.convert(blockInput).bytes);
    final t = Uint8List.fromList(u);

    for (var i = 1; i < iterations; i++) {
      u = Uint8List.fromList(hmac.convert(u).bytes);
      for (var j = 0; j < hashLen; j++) {
        t[j] ^= u[j];
      }
    }
    output.setRange((block - 1) * hashLen, block * hashLen, t);
  }
  return output.sublist(0, dkLen);
}

/// Comparaison en temps constant (évite les attaques temporelles).
bool constantTimeEquals(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  var diff = 0;
  for (var i = 0; i < a.length; i++) {
    diff |= a[i] ^ b[i];
  }
  return diff == 0;
}

Uint8List randomBytes(int length) {
  final rnd = math.Random.secure();
  return Uint8List.fromList(List.generate(length, (_) => rnd.nextInt(256)));
}

// --- RFC 4648 Base32 & RFC 6238 TOTP (Google Authenticator / Authy) --------

const _base32Alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';

String base32Encode(Uint8List bytes) {
  final out = StringBuffer();
  var buffer = 0;
  var bitsLeft = 0;
  for (final b in bytes) {
    buffer = (buffer << 8) | b;
    bitsLeft += 8;
    while (bitsLeft >= 5) {
      bitsLeft -= 5;
      out.write(_base32Alphabet[(buffer >> bitsLeft) & 0x1f]);
    }
  }
  if (bitsLeft > 0) {
    out.write(_base32Alphabet[(buffer << (5 - bitsLeft)) & 0x1f]);
  }
  return out.toString();
}

Uint8List base32Decode(String input) {
  final clean = input.toUpperCase().replaceAll(RegExp(r'[^A-Z2-7]'), '');
  final bytes = <int>[];
  var buffer = 0;
  var bitsLeft = 0;
  for (var i = 0; i < clean.length; i++) {
    final val = _base32Alphabet.indexOf(clean[i]);
    if (val < 0) continue;
    buffer = (buffer << 5) | val;
    bitsLeft += 5;
    if (bitsLeft >= 8) {
      bitsLeft -= 8;
      bytes.add((buffer >> bitsLeft) & 0xff);
    }
  }
  return Uint8List.fromList(bytes);
}

/// Génère un secret TOTP 160 bits compatible Google Authenticator / Authy.
String generateTotpSecret() => base32Encode(randomBytes(20));

/// Construit l'URI otpauth:// standard pour import dans un gestionnaire 2FA.
String buildOtpAuthUri({required String secret, required String account}) {
  final label = Uri.encodeComponent('Nimbus:$account');
  final issuer = Uri.encodeComponent('Nimbus');
  return 'otpauth://totp/$label?secret=$secret&issuer=$issuer&algorithm=SHA1&digits=6&period=30';
}

/// Calcule le code TOTP 6 chiffres RFC 6238 (HMAC-SHA1, période 30 s).
String generateTotpCode(
  String base32Secret, {
  DateTime? time,
  int stepOffset = 0,
  int periodSeconds = 30,
}) {
  final key = base32Decode(base32Secret);
  final nowSec = (time ?? DateTime.now()).millisecondsSinceEpoch ~/ 1000;
  final counter = (nowSec ~/ periodSeconds) + stepOffset;
  final msg = Uint8List(8);
  var c = counter;
  for (var i = 7; i >= 0; i--) {
    msg[i] = c & 0xff;
    c >>= 8;
  }
  final hash = Hmac(sha1, key).convert(msg).bytes;
  final offset = hash[hash.length - 1] & 0x0f;
  final binary = ((hash[offset] & 0x7f) << 24) |
      ((hash[offset + 1] & 0xff) << 16) |
      ((hash[offset + 2] & 0xff) << 8) |
      (hash[offset + 3] & 0xff);
  return (binary % 1000000).toString().padLeft(6, '0');
}

/// Vérifie un code TOTP avec tolérance de ±30 s (dérive d'horloge) en temps constant.
bool verifyTotpCode(String base32Secret, String code, {DateTime? time}) {
  final clean = code.replaceAll(RegExp(r'\s+'), '');
  if (!RegExp(r'^\d{6}$').hasMatch(clean)) return false;
  final inputBytes = utf8.encode(clean);
  var matched = false;
  for (final offset in const [-1, 0, 1]) {
    final expected =
        utf8.encode(generateTotpCode(base32Secret, time: time, stepOffset: offset));
    if (constantTimeEquals(inputBytes, expected)) {
      matched = true;
    }
  }
  return matched;
}

// --- Chiffrement authentifié (CTR-SHA256 + Encrypt-then-MAC HMAC-SHA256) ---

/// Chiffre une chaîne UTF-8 avec une clé 256 bits + nonce 128 bits aléatoire
/// et authentifie le texte chiffré (HMAC-SHA256, Encrypt-then-MAC).
String encryptSecret(String plaintext, Uint8List masterKey) {
  final encKey = Hmac(sha256, masterKey).convert(utf8.encode('nimbus:enc')).bytes;
  final macKey = Hmac(sha256, masterKey).convert(utf8.encode('nimbus:mac')).bytes;
  final nonce = randomBytes(16);
  final plain = utf8.encode(plaintext);
  final cipher = Uint8List(plain.length);

  var offset = 0;
  var counter = 0;
  while (offset < plain.length) {
    final blockInput = Uint8List(20)
      ..setRange(0, 16, nonce)
      ..[16] = (counter >> 24) & 0xff
      ..[17] = (counter >> 16) & 0xff
      ..[18] = (counter >> 8) & 0xff
      ..[19] = counter & 0xff;
    final keystream = Hmac(sha256, encKey).convert(blockInput).bytes;
    final take = math.min(keystream.length, plain.length - offset);
    for (var i = 0; i < take; i++) {
      cipher[offset + i] = plain[offset + i] ^ keystream[i];
    }
    offset += take;
    counter++;
  }

  final macInput = Uint8List(nonce.length + cipher.length)
    ..setRange(0, nonce.length, nonce)
    ..setRange(nonce.length, nonce.length + cipher.length, cipher);
  final tag = Hmac(sha256, macKey).convert(macInput).bytes;

  return 'enc:v1:${base64Url.encode(nonce)}.${base64Url.encode(cipher)}.${base64Url.encode(tag)}';
}

/// Déchiffre et vérifie l'intégrité (MAC) d'un secret chiffré par [encryptSecret].
/// Retourne `null` si le message a été altéré ou la clé est invalide.
String? decryptSecret(String encoded, Uint8List masterKey) {
  if (!encoded.startsWith('enc:v1:')) return encoded;
  final parts = encoded.substring(7).split('.');
  if (parts.length != 3) return null;
  try {
    final nonce = base64Url.decode(parts[0]);
    final cipher = base64Url.decode(parts[1]);
    final tag = base64Url.decode(parts[2]);

    final encKey =
        Hmac(sha256, masterKey).convert(utf8.encode('nimbus:enc')).bytes;
    final macKey =
        Hmac(sha256, masterKey).convert(utf8.encode('nimbus:mac')).bytes;

    final macInput = Uint8List(nonce.length + cipher.length)
      ..setRange(0, nonce.length, nonce)
      ..setRange(nonce.length, nonce.length + cipher.length, cipher);
    final expectedTag = Hmac(sha256, macKey).convert(macInput).bytes;
    if (!constantTimeEquals(tag, expectedTag)) return null;

    final plain = Uint8List(cipher.length);
    var offset = 0;
    var counter = 0;
    while (offset < cipher.length) {
      final blockInput = Uint8List(20)
        ..setRange(0, 16, nonce)
        ..[16] = (counter >> 24) & 0xff
        ..[17] = (counter >> 16) & 0xff
        ..[18] = (counter >> 8) & 0xff
        ..[19] = counter & 0xff;
      final keystream = Hmac(sha256, encKey).convert(blockInput).bytes;
      final take = math.min(keystream.length, cipher.length - offset);
      for (var i = 0; i < take; i++) {
        plain[offset + i] = cipher[offset + i] ^ keystream[i];
      }
      offset += take;
      counter++;
    }
    return utf8.decode(plain);
  } catch (_) {
    return null;
  }
}

// ---------------------------------------------------------------------------
// JOURNAL D'AUDIT SÉCURITÉ
// ---------------------------------------------------------------------------

enum SecurityEventKind {
  vaultCreated,
  unlocked,
  failedLogin,
  lockedOut,
  sessionLocked,
  totpEnabled,
  totpDisabled,
  recoveryUsed,
  passwordChanged,
  tokenRotated,
}

class SecurityEvent {
  final SecurityEventKind kind;
  final String detail;
  final DateTime at;
  final bool warning;

  const SecurityEvent(
    this.kind,
    this.detail,
    this.at, {
    this.warning = false,
  });

  Map<String, dynamic> toJson() => {
        'kind': kind.name,
        'detail': detail,
        'at': at.toIso8601String(),
        'warning': warning,
      };

  factory SecurityEvent.fromJson(Map<String, dynamic> j) => SecurityEvent(
        SecurityEventKind.values
            .byName(j['kind'] as String? ?? SecurityEventKind.unlocked.name),
        j['detail'] as String? ?? '',
        DateTime.tryParse(j['at'] as String? ?? '') ?? DateTime.now(),
        warning: j['warning'] as bool? ?? false,
      );
}

// ---------------------------------------------------------------------------
// RÉSULTAT D'AUTHENTIFICATION
// ---------------------------------------------------------------------------

enum AuthOutcome {
  success,
  invalidPassword,
  totpRequired,
  invalidTotp,
  lockedOut,
}

class AuthResult {
  final AuthOutcome outcome;
  final int remainingAttempts;
  final Duration lockoutRemaining;

  const AuthResult(
    this.outcome, {
    this.remainingAttempts = 5,
    this.lockoutRemaining = Duration.zero,
  });

  bool get ok => outcome == AuthOutcome.success;
}

// ---------------------------------------------------------------------------
// COFFRE-FORT & CONTRÔLEUR DE SÉCURITÉ GLOBAL
// ---------------------------------------------------------------------------

class SecurityVault extends ChangeNotifier {
  static final SecurityVault instance = SecurityVault._();
  SecurityVault._();

  static const _kMetaKey = 'nimbus_security_meta_v1';
  static const _kVaultKeyKey = 'nimbus_vault_master_key_v1';
  static const _kPassHashKey = 'nimbus_pass_hash_v1';
  static const _kPassSaltKey = 'nimbus_pass_salt_v1';
  static const _kTotpSecretKey = 'nimbus_totp_secret_v1';
  static const _kRecoveryHashesKey = 'nimbus_recovery_hashes_v1';

  static const int maxAttemptsBeforeLockout = 5;

  FlutterSecureStorage _secure = const FlutterSecureStorage();
  final Map<String, String> _memoryFallback = {};
  bool _useMemoryFallback = false;

  Uint8List? _masterKey;
  bool _hasAccount = false;
  bool _unlocked = false;
  bool _totpEnabled = false;
  int _failedAttempts = 0;
  int _lockoutTier = 0;
  DateTime? _lockedUntil;
  DateTime? _backgroundedAt;

  /// Délai de verrouillage auto en minutes (`0` = immédiat, `-1` = manuel).
  int _autoLockMinutes = 1;
  bool _clipboardAutoClear = true;
  final List<SecurityEvent> _auditLog = [];
  Timer? _clipboardTimer;
  String? _lastCopiedSecret;

  /// Pour les tests : permet d'injecter un nombre d'itérations rapide.
  @visibleForTesting
  int pbkdf2Iterations = 20000;

  bool get hasAccount => _hasAccount;
  bool get isUnlocked => _unlocked;
  bool get totpEnabled => _totpEnabled;
  int get failedAttempts => _failedAttempts;
  int get autoLockMinutes => _autoLockMinutes;
  bool get clipboardAutoClear => _clipboardAutoClear;
  List<SecurityEvent> get auditLog => List.unmodifiable(_auditLog);

  bool get isLockedOut =>
      _lockedUntil != null && DateTime.now().isBefore(_lockedUntil!);

  Duration get lockoutRemaining {
    final until = _lockedUntil;
    if (until == null) return Duration.zero;
    final diff = until.difference(DateTime.now());
    return diff.isNegative ? Duration.zero : diff;
  }

  /// Score global de sécurité (0..100) pour informer l'utilisateur dans le centre sécurité.
  int get securityScore {
    var score = 20; // HTTPS + R8 + allowBackup=false
    if (_hasAccount) score += 30; // Mot de passe maître PBKDF2-SHA256
    if (_totpEnabled) score += 25; // Vrai 2FA TOTP RFC 6238
    if (_autoLockMinutes >= 0 && _autoLockMinutes <= 5) score += 15;
    if (_clipboardAutoClear) score += 10;
    return score.clamp(0, 100);
  }

  // -- stockage matériel sécurisé (Keystore Android / Keychain iOS / WebCrypto)

  Future<String?> _readSecure(String key) async {
    if (_useMemoryFallback) return _memoryFallback[key];
    try {
      return await _secure.read(key: key);
    } catch (e) {
      debugPrint('SecureStorage read fallback ($key): $e');
      _useMemoryFallback = true;
      return _memoryFallback[key];
    }
  }

  Future<void> _writeSecure(String key, String value) async {
    _memoryFallback[key] = value;
    if (_useMemoryFallback) return;
    try {
      await _secure.write(key: key, value: value);
    } catch (e) {
      debugPrint('SecureStorage write fallback ($key): $e');
      _useMemoryFallback = true;
    }
  }

  Future<void> _deleteSecure(String key) async {
    _memoryFallback.remove(key);
    if (_useMemoryFallback) return;
    try {
      await _secure.delete(key: key);
    } catch (e) {
      debugPrint('SecureStorage delete fallback ($key): $e');
    }
  }

  /// Initialise le coffre au démarrage : charge la clé maître matérielle et les métadonnées.
  Future<void> init({FlutterSecureStorage? storage}) async {
    if (storage != null) _secure = storage;
    _useMemoryFallback = false;

    // 1. Clé maître 256 bits dans Keystore / Keychain / WebCrypto
    var encodedKey = await _readSecure(_kVaultKeyKey);
    if (encodedKey == null || encodedKey.isEmpty) {
      final fresh = randomBytes(32);
      encodedKey = base64Url.encode(fresh);
      await _writeSecure(_kVaultKeyKey, encodedKey);
      _masterKey = fresh;
    } else {
      try {
        _masterKey = base64Url.decode(encodedKey);
      } catch (_) {
        final fresh = randomBytes(32);
        await _writeSecure(_kVaultKeyKey, base64Url.encode(fresh));
        _masterKey = fresh;
      }
    }

    // 2. Présence du mot de passe maître
    final passHash = await _readSecure(_kPassHashKey);
    _hasAccount = passHash != null && passHash.isNotEmpty;
    _unlocked = false;

    // 3. Présence du secret TOTP
    final totpSecret = await _readSecure(_kTotpSecretKey);
    _totpEnabled = totpSecret != null && totpSecret.isNotEmpty;

    // 4. Métadonnées (anti-bruteforce, préférences, journal d'audit)
    final meta = LocalStorage.instance.getJson(_kMetaKey);
    if (meta != null) {
      _failedAttempts = (meta['failedAttempts'] as num?)?.toInt() ?? 0;
      _lockoutTier = (meta['lockoutTier'] as num?)?.toInt() ?? 0;
      final lockedStr = meta['lockedUntil'] as String?;
      _lockedUntil = lockedStr != null ? DateTime.tryParse(lockedStr) : null;
      _autoLockMinutes = (meta['autoLockMinutes'] as num?)?.toInt() ?? 1;
      _clipboardAutoClear = meta['clipboardAutoClear'] as bool? ?? true;
      final rawLog = meta['auditLog'];
      if (rawLog is List) {
        _auditLog
          ..clear()
          ..addAll(
            rawLog
                .whereType<Map<String, dynamic>>()
                .map(SecurityEvent.fromJson),
          );
      }
    }

    notifyListeners();
  }

  /// Chiffre une valeur secrète (variable d'env, jeton CLI) avec la clé maître matérielle.
  String protectSecret(String plaintext) {
    final key = _masterKey;
    if (key == null || plaintext.isEmpty) return plaintext;
    return encryptSecret(plaintext, key);
  }

  /// Déchiffre une valeur secrète protégée par [protectSecret].
  String unprotectSecret(String stored) {
    final key = _masterKey;
    if (key == null || !stored.startsWith('enc:v1:')) return stored;
    return decryptSecret(stored, key) ?? '••••••••';
  }

  // -- création de compte / authentification --------------------------------

  /// Crée le coffre maître avec mot de passe fort (PBKDF2-HMAC-SHA256 + sel 128 bits).
  Future<void> createVault(String password) async {
    final salt = randomBytes(16);
    final hash = pbkdf2Sha256(
      password: password,
      salt: salt,
      iterations: pbkdf2Iterations,
    );
    await _writeSecure(_kPassSaltKey, base64Url.encode(salt));
    await _writeSecure(_kPassHashKey, base64Url.encode(hash));

    _hasAccount = true;
    _unlocked = true;
    _failedAttempts = 0;
    _lockoutTier = 0;
    _lockedUntil = null;
    _record(
      SecurityEventKind.vaultCreated,
      'Coffre sécurisé créé (PBKDF2-SHA256)',
    );
    _saveMeta();
    notifyListeners();
  }

  /// Authentifie l'utilisateur (mot de passe + TOTP/code de secours si 2FA actif).
  Future<AuthResult> unlock({
    required String password,
    String? totpOrRecovery,
  }) async {
    if (isLockedOut) {
      return AuthResult(
        AuthOutcome.lockedOut,
        remainingAttempts: 0,
        lockoutRemaining: lockoutRemaining,
      );
    }

    final saltB64 = await _readSecure(_kPassSaltKey);
    final hashB64 = await _readSecure(_kPassHashKey);
    if (saltB64 == null || hashB64 == null) {
      return const AuthResult(AuthOutcome.invalidPassword);
    }

    final salt = base64Url.decode(saltB64);
    final expectedHash = base64Url.decode(hashB64);
    final candidateHash = pbkdf2Sha256(
      password: password,
      salt: salt,
      iterations: pbkdf2Iterations,
    );

    if (!constantTimeEquals(candidateHash, expectedHash)) {
      return _registerFailure(
        AuthOutcome.invalidPassword,
        'Tentative échouée : mot de passe incorrect',
      );
    }

    if (_totpEnabled) {
      final code = totpOrRecovery?.trim() ?? '';
      if (code.isEmpty) {
        return const AuthResult(AuthOutcome.totpRequired);
      }
      final secret = await _readSecure(_kTotpSecretKey) ?? '';
      final totpOk = verifyTotpCode(secret, code);
      var recoveryOk = false;
      if (!totpOk) {
        recoveryOk = await _consumeRecoveryCode(code);
      }
      if (!totpOk && !recoveryOk) {
        return _registerFailure(
          AuthOutcome.invalidTotp,
          'Tentative échouée : code 2FA invalide',
        );
      }
      if (recoveryOk) {
        _record(
          SecurityEventKind.recoveryUsed,
          'Code de secours 2FA utilisé (usage unique)',
          warning: true,
        );
      }
    }

    _failedAttempts = 0;
    _lockoutTier = 0;
    _lockedUntil = null;
    _unlocked = true;
    _record(SecurityEventKind.unlocked, 'Session déverrouillée');
    _saveMeta();
    notifyListeners();
    return const AuthResult(AuthOutcome.success);
  }

  AuthResult _registerFailure(AuthOutcome outcome, String reason) {
    _failedAttempts++;
    _record(SecurityEventKind.failedLogin, reason, warning: true);

    if (_failedAttempts >= maxAttemptsBeforeLockout) {
      const lockoutSeconds = [30, 120, 300, 900];
      final seconds =
          lockoutSeconds[_lockoutTier.clamp(0, lockoutSeconds.length - 1)];
      _lockedUntil = DateTime.now().add(Duration(seconds: seconds));
      _lockoutTier = (_lockoutTier + 1).clamp(0, lockoutSeconds.length - 1);
      _failedAttempts = 0;
      _record(
        SecurityEventKind.lockedOut,
        'Protection anti-bruteforce : blocage ${seconds}s',
        warning: true,
      );
      _saveMeta();
      notifyListeners();
      return AuthResult(
        AuthOutcome.lockedOut,
        remainingAttempts: 0,
        lockoutRemaining: Duration(seconds: seconds),
      );
    }

    _saveMeta();
    notifyListeners();
    return AuthResult(
      outcome,
      remainingAttempts: maxAttemptsBeforeLockout - _failedAttempts,
    );
  }

  /// Change le mot de passe maître après vérification de l'ancien.
  Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final saltB64 = await _readSecure(_kPassSaltKey);
    final hashB64 = await _readSecure(_kPassHashKey);
    if (saltB64 == null || hashB64 == null) return false;

    final currentHash = pbkdf2Sha256(
      password: currentPassword,
      salt: base64Url.decode(saltB64),
      iterations: pbkdf2Iterations,
    );
    if (!constantTimeEquals(currentHash, base64Url.decode(hashB64))) {
      _record(
        SecurityEventKind.failedLogin,
        'Changement de mot de passe refusé (ancien mot de passe invalide)',
        warning: true,
      );
      _saveMeta();
      notifyListeners();
      return false;
    }

    final newSalt = randomBytes(16);
    final newHash = pbkdf2Sha256(
      password: newPassword,
      salt: newSalt,
      iterations: pbkdf2Iterations,
    );
    await _writeSecure(_kPassSaltKey, base64Url.encode(newSalt));
    await _writeSecure(_kPassHashKey, base64Url.encode(newHash));
    _record(
      SecurityEventKind.passwordChanged,
      'Mot de passe maître mis à jour',
    );
    _saveMeta();
    notifyListeners();
    return true;
  }

  // -- Vrai 2FA TOTP (RFC 6238) + codes de secours --------------------------

  /// Active le 2FA après vérification d'un vrai code 6 chiffres issu du secret.
  /// Retourne les 8 codes de secours (à afficher une seule fois) ou `null` si code invalide.
  Future<List<String>?> enableTotp({
    required String secret,
    required String verificationCode,
  }) async {
    if (!verifyTotpCode(secret, verificationCode)) return null;

    final recoveryCodes = _generateRecoveryCodes();
    final hashes = recoveryCodes
        .map((c) => sha256.convert(utf8.encode(_normalizeRecovery(c))).toString())
        .toList();

    await _writeSecure(_kTotpSecretKey, secret);
    await _writeSecure(_kRecoveryHashesKey, jsonEncode(hashes));
    _totpEnabled = true;
    _record(
      SecurityEventKind.totpEnabled,
      '2FA TOTP (RFC 6238) activé + 8 codes de secours',
    );
    _saveMeta();
    notifyListeners();
    return recoveryCodes;
  }

  /// Désactive le 2FA après confirmation du mot de passe maître.
  Future<bool> disableTotp(String currentPassword) async {
    final saltB64 = await _readSecure(_kPassSaltKey);
    final hashB64 = await _readSecure(_kPassHashKey);
    if (saltB64 == null || hashB64 == null) return false;

    final candidate = pbkdf2Sha256(
      password: currentPassword,
      salt: base64Url.decode(saltB64),
      iterations: pbkdf2Iterations,
    );
    if (!constantTimeEquals(candidate, base64Url.decode(hashB64))) {
      return false;
    }

    await _deleteSecure(_kTotpSecretKey);
    await _deleteSecure(_kRecoveryHashesKey);
    _totpEnabled = false;
    _record(
      SecurityEventKind.totpDisabled,
      '2FA TOTP désactivé',
      warning: true,
    );
    _saveMeta();
    notifyListeners();
    return true;
  }

  List<String> _generateRecoveryCodes() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final rnd = math.Random.secure();
    String part() => List.generate(4, (_) => chars[rnd.nextInt(chars.length)]).join();
    return List.generate(8, (_) => '${part()}-${part()}');
  }

  String _normalizeRecovery(String raw) =>
      raw.trim().toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');

  Future<bool> _consumeRecoveryCode(String input) async {
    final normalized = _normalizeRecovery(input);
    if (normalized.length != 8) return false;
    final raw = await _readSecure(_kRecoveryHashesKey);
    if (raw == null) return false;
    try {
      final list = (jsonDecode(raw) as List).whereType<String>().toList();
      final candidateHash = sha256.convert(utf8.encode(normalized)).toString();
      final idx = list.indexWhere(
        (h) => constantTimeEquals(utf8.encode(h), utf8.encode(candidateHash)),
      );
      if (idx < 0) return false;
      list.removeAt(idx);
      await _writeSecure(_kRecoveryHashesKey, jsonEncode(list));
      return true;
    } catch (_) {
      return false;
    }
  }

  // -- Verrouillage, cycle de vie & presse-papiers --------------------------

  void lock({String reason = 'Session verrouillée manuellement'}) {
    if (!_hasAccount || !_unlocked) return;
    _unlocked = false;
    _record(SecurityEventKind.sessionLocked, reason);
    _saveMeta();
    notifyListeners();
  }

  void onAppBackgrounded() {
    if (!_hasAccount || !_unlocked) return;
    if (_autoLockMinutes == 0) {
      lock(reason: 'Verrouillage auto (arrière-plan)');
    } else if (_autoLockMinutes > 0) {
      _backgroundedAt = DateTime.now();
    }
  }

  void onAppResumed() {
    final bg = _backgroundedAt;
    _backgroundedAt = null;
    if (!_hasAccount || !_unlocked || bg == null || _autoLockMinutes < 0) return;
    if (DateTime.now().difference(bg) >= Duration(minutes: _autoLockMinutes)) {
      lock(reason: 'Verrouillage auto après inactivité');
    }
  }

  void setAutoLockMinutes(int minutes) {
    _autoLockMinutes = minutes;
    _saveMeta();
    notifyListeners();
  }

  void setClipboardAutoClear(bool enabled) {
    _clipboardAutoClear = enabled;
    _saveMeta();
    notifyListeners();
  }

  /// Planifie l'effacement automatique du presse-papiers 30 s après la copie d'un secret.
  void scheduleClipboardWipe(String secretValue) {
    if (!_clipboardAutoClear) return;
    _lastCopiedSecret = secretValue;
    _clipboardTimer?.cancel();
    _clipboardTimer = Timer(const Duration(seconds: 30), () async {
      try {
        final current = await Clipboard.getData(Clipboard.kTextPlain);
        if (current?.text == _lastCopiedSecret) {
          await Clipboard.setData(const ClipboardData(text: ''));
        }
      } catch (_) {}
      _lastCopiedSecret = null;
    });
  }

  void recordTokenRotation() {
    _record(SecurityEventKind.tokenRotated, 'Jeton CLI Nimbus régénéré');
    _saveMeta();
    notifyListeners();
  }

  /// Effacement d'urgence / réinitialisation du coffre (permet de recréer un mot de passe).
  Future<void> wipeVault() async {
    _clipboardTimer?.cancel();
    await _deleteSecure(_kPassHashKey);
    await _deleteSecure(_kPassSaltKey);
    await _deleteSecure(_kTotpSecretKey);
    await _deleteSecure(_kRecoveryHashesKey);
    _hasAccount = false;
    _unlocked = false;
    _totpEnabled = false;
    _failedAttempts = 0;
    _lockoutTier = 0;
    _lockedUntil = null;
    _auditLog.clear();
    await LocalStorage.instance.remove(_kMetaKey);
    notifyListeners();
  }

  /// Utilitaire de test pour passer l'écran de verrouillage dans les tests UI existants.
  @visibleForTesting
  void unlockForTesting() {
    _hasAccount = true;
    _unlocked = true;
    _masterKey ??= randomBytes(32);
    notifyListeners();
  }

  @visibleForTesting
  void resetForTesting() {
    _clipboardTimer?.cancel();
    _memoryFallback.clear();
    _useMemoryFallback = true;
    _masterKey = randomBytes(32);
    _hasAccount = false;
    _unlocked = false;
    _totpEnabled = false;
    _failedAttempts = 0;
    _lockoutTier = 0;
    _lockedUntil = null;
    _backgroundedAt = null;
    _autoLockMinutes = 1;
    _clipboardAutoClear = true;
    _auditLog.clear();
    pbkdf2Iterations = 200; // Rapide en test unitaire
    notifyListeners();
  }

  void _record(SecurityEventKind kind, String detail, {bool warning = false}) {
    _auditLog.insert(0, SecurityEvent(kind, detail, DateTime.now(), warning: warning));
    if (_auditLog.length > 40) {
      _auditLog.removeRange(40, _auditLog.length);
    }
  }

  void _saveMeta() {
    LocalStorage.instance.setJson(_kMetaKey, {
      'failedAttempts': _failedAttempts,
      'lockoutTier': _lockoutTier,
      'lockedUntil': _lockedUntil?.toIso8601String(),
      'autoLockMinutes': _autoLockMinutes,
      'clipboardAutoClear': _clipboardAutoClear,
      'auditLog': _auditLog.map((e) => e.toJson()).toList(),
    });
  }
}
