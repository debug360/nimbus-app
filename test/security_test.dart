import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mon_playstore/hosting.dart';
import 'package:mon_playstore/security.dart';
import 'package:mon_playstore/storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    LocalStorage.instance.reset();
    await LocalStorage.instance.init();
    SecurityVault.instance.resetForTesting();
    Hosting.instance.resetDemo();
  });

  group('Primitives cryptographiques', () {
    test('PBKDF2-HMAC-SHA256 dérive une clé déterministe et sensible au sel', () {
      final salt1 = Uint8List.fromList(List.generate(16, (i) => i));
      final salt2 = Uint8List.fromList(List.generate(16, (i) => i + 1));

      final k1a = pbkdf2Sha256(password: 'Acier2026!', salt: salt1, iterations: 200);
      final k1b = pbkdf2Sha256(password: 'Acier2026!', salt: salt1, iterations: 200);
      final k2 = pbkdf2Sha256(password: 'Acier2026!', salt: salt2, iterations: 200);

      expect(constantTimeEquals(k1a, k1b), isTrue);
      expect(constantTimeEquals(k1a, k2), isFalse);
      expect(k1a.length, 32);
    });

    test('Encrypt-then-MAC chiffre, déchiffre et détecte toute altération', () {
      final key = randomBytes(32);
      const secret = 'sk_live_super_secret_key_999';

      final enc1 = encryptSecret(secret, key);
      final enc2 = encryptSecret(secret, key);

      // Nonce aléatoire → deux chiffrements du même secret sont différents.
      expect(enc1, isNot(enc2));
      expect(enc1.contains(secret), isFalse);
      expect(decryptSecret(enc1, key), secret);
      expect(decryptSecret(enc2, key), secret);

      // Altération d'un octet du texte chiffré → MAC rejeté (null).
      final parts = enc1.substring(7).split('.');
      final tamperedCipher = base64Url.decode(parts[1]);
      tamperedCipher[0] ^= 0xff;
      final tampered = 'enc:v1:${parts[0]}.${base64Url.encode(tamperedCipher)}.${parts[2]}';
      expect(decryptSecret(tampered, key), isNull);

      // Mauvaise clé → MAC rejeté (null).
      expect(decryptSecret(enc1, randomBytes(32)), isNull);
    });

    test('TOTP RFC 6238 génère et vérifie les codes 6 chiffres', () {
      final secret = generateTotpSecret();
      final now = DateTime.utc(2026, 12, 1, 12, 0, 0);
      final code = generateTotpCode(secret, time: now);

      expect(RegExp(r'^\d{6}$').hasMatch(code), isTrue);
      expect(verifyTotpCode(secret, code, time: now), isTrue);
      // Tolérance de ±30 s (fenêtre adjacente).
      expect(
        verifyTotpCode(secret, code, time: now.add(const Duration(seconds: 25))),
        isTrue,
      );
      expect(verifyTotpCode(secret, '000000', time: now), isFalse);
    });

    test('PasswordPolicy rejette les mots de passe faibles et accepte les forts', () {
      expect(PasswordPolicy.evaluate('123456').isValid, isFalse);
      expect(PasswordPolicy.evaluate('motdepasse').isValid, isFalse);
      expect(PasswordPolicy.evaluate('Nimbus2026').isValid, isTrue);
      expect(PasswordPolicy.evaluate('Nimbus2026!').score, 4);
    });
  });

  group('SecurityVault — coffre, 2FA, anti-bruteforce & chiffrement au repos', () {
    test('création de coffre, verrouillage, déverrouillage et anti-bruteforce', () async {
      final vault = SecurityVault.instance;
      expect(vault.hasAccount, isFalse);
      expect(vault.isUnlocked, isFalse);

      await vault.createVault('NimbusAcier2026!');
      expect(vault.hasAccount, isTrue);
      expect(vault.isUnlocked, isTrue);

      vault.lock();
      expect(vault.isUnlocked, isFalse);

      // 4 échecs → reste déverrouillable
      for (var i = 0; i < 4; i++) {
        final r = await vault.unlock(password: 'MauvaisPass1!');
        expect(r.outcome, AuthOutcome.invalidPassword);
        expect(vault.isLockedOut, isFalse);
      }

      // 5e échec → blocage anti-bruteforce activé
      final blocked = await vault.unlock(password: 'MauvaisPass1!');
      expect(blocked.outcome, AuthOutcome.lockedOut);
      expect(vault.isLockedOut, isTrue);
      expect(vault.lockoutRemaining.inSeconds, greaterThan(0));
    });

    test('2FA TOTP + codes de secours à usage unique', () async {
      final vault = SecurityVault.instance;
      await vault.createVault('NimbusAcier2026!');

      final secret = generateTotpSecret();
      // Code invalide refusé
      expect(
        await vault.enableTotp(secret: secret, verificationCode: '999999'),
        isNull,
      );

      final validCode = generateTotpCode(secret);
      final recoveryCodes =
          await vault.enableTotp(secret: secret, verificationCode: validCode);
      expect(recoveryCodes, isNotNull);
      expect(recoveryCodes!.length, 8);
      expect(vault.totpEnabled, isTrue);

      vault.lock();

      // Sans code 2FA → totpRequired
      final need2fa = await vault.unlock(password: 'NimbusAcier2026!');
      expect(need2fa.outcome, AuthOutcome.totpRequired);

      // Avec un code de secours → succès + code brûlé (ne marche qu'une fois)
      final r1 = await vault.unlock(
        password: 'NimbusAcier2026!',
        totpOrRecovery: recoveryCodes.first,
      );
      expect(r1.ok, isTrue);

      vault.lock();
      final r2 = await vault.unlock(
        password: 'NimbusAcier2026!',
        totpOrRecovery: recoveryCodes.first,
      );
      expect(r2.outcome, AuthOutcome.invalidTotp);

      // Avec un vrai code TOTP → succès
      final r3 = await vault.unlock(
        password: 'NimbusAcier2026!',
        totpOrRecovery: generateTotpCode(secret),
      );
      expect(r3.ok, isTrue);
    });

    test('les variables secrètes et le jeton CLI ne sont jamais stockés en clair', () {
      final h = Hosting.instance;
      final p = h.byId('vitefaire');
      const secretVal = 'TOP_SECRET_STRIPE_LIVE_4242';
      h.upsertEnv(p, EnvVar('ULTRA_SECRET', secretVal, secret: true));

      final rawStored = LocalStorage.instance.getString('nimbus_hosting_state_v1') ?? '';
      expect(rawStored.contains(secretVal), isFalse);
      expect(rawStored.contains(h.cliToken), isFalse);
      expect(rawStored.contains('enc:v1:'), isTrue);

      // Au rechargement, la valeur est correctement déchiffrée en mémoire.
      h.projects.clear();
      h.load();
      final reloaded = h.byId('vitefaire').env.firstWhere((e) => e.key == 'ULTRA_SECRET');
      expect(reloaded.value, secretVal);
    });
  });
}
