import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data.dart';
import '../hosting.dart';
import '../security.dart';
import '../theme.dart';
import '../ui.dart';
import '../widgets.dart';

/// Écran de sécurité d'entrée :
/// • Première ouverture → création du coffre chiffré avec politique de mot de passe fort.
/// • Ouvertures suivantes / reprise après verrouillage → connexion sécurisée + 2FA TOTP + anti-bruteforce.
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _nameCtrl = TextEditingController(text: Hosting.instance.userName);
  final _emailCtrl = TextEditingController(text: Hosting.instance.userEmail);
  final _passCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  final _totpCtrl = TextEditingController();

  bool _obscure = true;
  bool _busy = false;
  String? _error;
  Timer? _lockoutTicker;

  @override
  void initState() {
    super.initState();
    _syncLockoutTicker();
  }

  @override
  void dispose() {
    _lockoutTicker?.cancel();
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _confirmCtrl.dispose();
    _totpCtrl.dispose();
    super.dispose();
  }

  void _syncLockoutTicker() {
    _lockoutTicker?.cancel();
    if (SecurityVault.instance.isLockedOut) {
      _lockoutTicker = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!mounted) {
          t.cancel();
          return;
        }
        if (!SecurityVault.instance.isLockedOut) {
          t.cancel();
        }
        setState(() {});
      });
    }
  }

  Future<void> _submitCreate() async {
    FocusScope.of(context).unfocus();
    final name = _nameCtrl.text.trim();
    final email = _emailCtrl.text.trim();
    final pass = _passCtrl.text;
    final confirm = _confirmCtrl.text;
    final policy = PasswordPolicy.evaluate(pass);

    if (name.length < 2) {
      setState(() => _error = 'Entrez votre nom (2 caractères minimum).');
      return;
    }
    if (!email.contains('@') || !email.contains('.')) {
      setState(() => _error = 'Entrez une adresse e-mail valide.');
      return;
    }
    if (!policy.isValid) {
      setState(() => _error =
          'Mot de passe trop faible : 8 caractères min., majuscule, minuscule et chiffre requis.');
      return;
    }
    if (pass != confirm) {
      setState(() => _error = 'Les deux mots de passe ne correspondent pas.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });
    HapticFeedback.mediumImpact();
    Hosting.instance.updateProfile(name: name, email: email);
    await SecurityVault.instance.createVault(pass);
    if (!mounted) return;
    _passCtrl.clear();
    _confirmCtrl.clear();
    setState(() => _busy = false);
  }

  Future<void> _submitUnlock() async {
    FocusScope.of(context).unfocus();
    final vault = SecurityVault.instance;
    if (vault.isLockedOut) {
      _syncLockoutTicker();
      return;
    }
    final pass = _passCtrl.text;
    if (pass.isEmpty) {
      setState(() => _error = 'Entrez votre mot de passe maître.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    final result = await vault.unlock(
      password: pass,
      totpOrRecovery: _totpCtrl.text.trim(),
    );

    if (!mounted) return;
    setState(() => _busy = false);

    switch (result.outcome) {
      case AuthOutcome.success:
        HapticFeedback.lightImpact();
        _passCtrl.clear();
        _totpCtrl.clear();
        break;
      case AuthOutcome.invalidPassword:
        HapticFeedback.heavyImpact();
        setState(() => _error =
            'Mot de passe incorrect (${result.remainingAttempts} essai${result.remainingAttempts > 1 ? 's' : ''} restant${result.remainingAttempts > 1 ? 's' : ''}).');
        break;
      case AuthOutcome.totpRequired:
        setState(() =>
            _error = 'Saisissez votre code 2FA (6 chiffres) ou un code de secours.');
        break;
      case AuthOutcome.invalidTotp:
        HapticFeedback.heavyImpact();
        setState(() => _error =
            'Code 2FA invalide (${result.remainingAttempts} essai${result.remainingAttempts > 1 ? 's' : ''} restant${result.remainingAttempts > 1 ? 's' : ''}).');
        break;
      case AuthOutcome.lockedOut:
        HapticFeedback.heavyImpact();
        _syncLockoutTicker();
        setState(() => _error =
            'Trop de tentatives. Réessayez dans ${result.lockoutRemaining.inSeconds} s.');
        break;
    }
  }

  void _confirmWipeVault() {
    showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Réinitialiser le coffre ?'),
        content: const Text(
          'Par sécurité, un mot de passe oublié ne peut pas être récupéré. '
          'La réinitialisation efface votre coffre local et vos secrets chiffrés '
          'afin de créer un nouveau mot de passe maître.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Annuler'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kRed),
            onPressed: () async {
              Navigator.pop(c);
              await SecurityVault.instance.wipeVault();
              Hosting.instance.resetDemo();
              AppState.instance.reset();
              if (!mounted) return;
              _passCtrl.clear();
              _totpCtrl.clear();
              setState(() => _error = null);
              toast(context, 'Coffre réinitialisé · créez un nouveau mot de passe');
            },
            child: const Text('Tout effacer'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vault = SecurityVault.instance;
    return ListenableBuilder(
      listenable: vault,
      builder: (context, _) => Scaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(22, 24, 22, 32),
                children: [
                  _badge(vault.hasAccount),
                  const SizedBox(height: 20),
                  if (vault.hasAccount)
                    _unlockForm(context, vault)
                  else
                    _createForm(context),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _badge(bool locked) {
    return Center(
      child: Container(
        width: 72,
        height: 72,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: const LinearGradient(
            colors: [kBrand, kCyan],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          boxShadow: [
            BoxShadow(
              color: kBrand.withValues(alpha: 0.35),
              blurRadius: 26,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Icon(
          locked ? Icons.lock_rounded : Icons.shield_rounded,
          color: Colors.white,
          size: 34,
        ),
      ),
    );
  }

  Widget _createForm(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final policy = PasswordPolicy.evaluate(_passCtrl.text);
    final strengthColor = switch (policy.score) {
      0 || 1 => kRed,
      2 => kAmber,
      3 => kCyan,
      _ => kGreen,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Sécurisez votre coffre Nimbus',
          textAlign: TextAlign.center,
          style: t.headlineSmall,
        ),
        const SizedBox(height: 8),
        Text(
          'Chiffrement matériel Keystore/WebCrypto, hachage PBKDF2-SHA256 et protection anti-bruteforce.',
          textAlign: TextAlign.center,
          style: t.bodySmall?.copyWith(color: subtleText(context)),
        ),
        const SizedBox(height: 22),
        Panel(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _nameCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: _deco(context, 'Votre nom', Icons.person_outline_rounded),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: _deco(context, 'Adresse e-mail', Icons.mail_outline_rounded),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _passCtrl,
                obscureText: _obscure,
                onChanged: (_) => setState(() => _error = null),
                decoration: _deco(
                  context,
                  'Mot de passe maître',
                  Icons.key_rounded,
                  suffix: IconButton(
                    icon: Icon(
                      _obscure
                          ? Icons.visibility_rounded
                          : Icons.visibility_off_rounded,
                      size: 19,
                    ),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              // Jauge de robustesse en direct
              Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: (policy.score / 4).clamp(0.05, 1.0),
                        minHeight: 6,
                        backgroundColor: hairline(context),
                        valueColor: AlwaysStoppedAnimation(strengthColor),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    policy.label,
                    style: t.labelSmall?.copyWith(
                      color: strengthColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  _ruleChip(context, '8+ car.', policy.hasMinLength),
                  _ruleChip(
                      context, 'A-Z & a-z', policy.hasUpper && policy.hasLower),
                  _ruleChip(context, 'Chiffre', policy.hasDigit),
                  _ruleChip(context, 'Symbole', policy.hasSymbol),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _confirmCtrl,
                obscureText: _obscure,
                onChanged: (_) => setState(() => _error = null),
                onSubmitted: (_) => _submitCreate(),
                decoration: _deco(
                  context,
                  'Confirmer le mot de passe',
                  Icons.verified_user_outlined,
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                _errorBanner(_error!),
              ],
              const SizedBox(height: 18),
              GradientButton(
                label: 'Créer mon coffre sécurisé',
                icon: Icons.shield_rounded,
                busy: _busy,
                onPressed: _busy ? null : _submitCreate,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _unlockForm(BuildContext context, SecurityVault vault) {
    final t = Theme.of(context).textTheme;
    final lockedOut = vault.isLockedOut;
    final rem = vault.lockoutRemaining;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Nimbus verrouillé',
          textAlign: TextAlign.center,
          style: t.headlineSmall,
        ),
        const SizedBox(height: 6),
        Text(
          Hosting.instance.userEmail,
          textAlign: TextAlign.center,
          style: t.bodySmall?.copyWith(color: subtleText(context)),
        ),
        const SizedBox(height: 22),
        Panel(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _passCtrl,
                obscureText: _obscure,
                enabled: !lockedOut && !_busy,
                onChanged: (_) => setState(() => _error = null),
                onSubmitted: (_) => _submitUnlock(),
                decoration: _deco(
                  context,
                  'Mot de passe maître',
                  Icons.lock_outline_rounded,
                  suffix: IconButton(
                    icon: Icon(
                      _obscure
                          ? Icons.visibility_rounded
                          : Icons.visibility_off_rounded,
                      size: 19,
                    ),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ),
              ),
              if (vault.totpEnabled) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: _totpCtrl,
                  enabled: !lockedOut && !_busy,
                  keyboardType: TextInputType.text,
                  onChanged: (_) => setState(() => _error = null),
                  onSubmitted: (_) => _submitUnlock(),
                  decoration: _deco(
                    context,
                    'Code 2FA (6 chiffres) ou secours',
                    Icons.phonelink_lock_rounded,
                  ),
                ),
              ],
              if (lockedOut) ...[
                const SizedBox(height: 12),
                _errorBanner(
                  'Protection anti-bruteforce active : patientez ${rem.inMinutes > 0 ? '${rem.inMinutes} min ' : ''}${rem.inSeconds % 60} s.',
                ),
              ] else if (_error != null) ...[
                const SizedBox(height: 12),
                _errorBanner(_error!),
              ],
              const SizedBox(height: 18),
              GradientButton(
                label: lockedOut ? 'Verrouillé temporairement' : 'Déverrouiller',
                icon: Icons.lock_open_rounded,
                busy: _busy,
                onPressed: (lockedOut || _busy) ? null : _submitUnlock,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        TextButton(
          onPressed: _confirmWipeVault,
          child: Text(
            'Mot de passe oublié ? Réinitialiser le coffre',
            style: t.labelMedium?.copyWith(color: subtleText(context)),
          ),
        ),
      ],
    );
  }

  InputDecoration _deco(BuildContext context, String label, IconData icon,
      {Widget? suffix}) {
    final cs = Theme.of(context).colorScheme;
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, size: 19),
      suffixIcon: suffix,
      filled: true,
      fillColor: Theme.of(context).scaffoldBackgroundColor,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: hairline(context)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: hairline(context)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: cs.primary, width: 1.4),
      ),
    );
  }

  Widget _ruleChip(BuildContext context, String label, bool ok) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: (ok ? kGreen : subtleText(context)).withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            ok ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
            size: 13,
            color: ok ? kGreen : subtleText(context),
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: ok ? kGreen : subtleText(context),
                  fontSize: 11,
                ),
          ),
        ],
      ),
    );
  }

  Widget _errorBanner(String message) {
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: kRed.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: kRed.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline_rounded, size: 18, color: kRed),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: kRed,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
