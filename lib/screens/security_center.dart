import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../hosting.dart';
import '../security.dart';
import '../theme.dart';
import '../ui.dart';
import '../widgets.dart';

/// Centre de Sécurité Nimbus : score en direct, vrai 2FA TOTP (RFC 6238),
/// mot de passe maître, verrouillage auto, presse-papiers sécurisé et journal d'audit.
class SecurityCenterScreen extends StatelessWidget {
  const SecurityCenterScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final vault = SecurityVault.instance;

    return ListenableBuilder(
      listenable: vault,
      builder: (context, _) {
        final score = vault.securityScore;
        final scoreColor = score >= 85
            ? kGreen
            : score >= 60
                ? kAmber
                : kRed;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Centre de sécurité'),
            actions: [
              if (vault.hasAccount)
                IconButton(
                  tooltip: 'Verrouiller maintenant',
                  icon: const Icon(Icons.lock_rounded),
                  onPressed: () {
                    HapticFeedback.mediumImpact();
                    Navigator.of(context).popUntil((r) => r.isFirst);
                    vault.lock();
                  },
                ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
            children: [
              // --- Score de sécurité ---
              Panel(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: scoreColor.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(Icons.verified_user_rounded,
                              color: scoreColor, size: 26),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Niveau de protection', style: t.titleMedium),
                              Text(
                                score >= 85
                                    ? 'Sécurité d\'acier active'
                                    : 'Activez le 2FA pour atteindre 100 %',
                                style: t.bodySmall
                                    ?.copyWith(color: subtleText(context)),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          '$score %',
                          style: t.headlineSmall
                              ?.merge(tabular)
                              .copyWith(color: scoreColor),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _pill(context, 'PBKDF2-SHA256', true),
                        _pill(context, 'Encrypt-then-MAC', true),
                        _pill(context, 'Anti-bruteforce', true),
                        _pill(context, 'Anti-captures', true),
                        _pill(context, '2FA TOTP', vault.totpEnabled),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // --- Authentification & 2FA ---
              Text('Authentification', style: t.titleMedium),
              const SizedBox(height: 8),
              Panel(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    ListTile(
                      leading: _icon(
                          Icons.phonelink_lock_rounded,
                          vault.totpEnabled ? kGreen : cs.primary),
                      title: Text('Double authentification (TOTP)',
                          style: t.titleSmall),
                      subtitle: Text(
                        vault.totpEnabled
                            ? 'Actif · Google Authenticator / Authy (RFC 6238)'
                            : 'Désactivé · recommandé pour une sécurité maximale',
                        style: t.labelSmall
                            ?.copyWith(color: subtleText(context)),
                      ),
                      trailing: FilledButton.tonal(
                        onPressed: () => vault.totpEnabled
                            ? _openDisableTotp(context)
                            : _openEnableTotp(context),
                        child: Text(vault.totpEnabled ? 'Gérer' : 'Activer'),
                      ),
                    ),
                    Divider(height: 1, indent: 56, color: hairline(context)),
                    ListTile(
                      leading: _icon(Icons.password_rounded, cs.primary),
                      title: Text('Changer le mot de passe maître',
                          style: t.titleSmall),
                      subtitle: Text(
                        'Re-dérive votre empreinte PBKDF2-SHA256 avec un nouveau sel',
                        style: t.labelSmall
                            ?.copyWith(color: subtleText(context)),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => _openChangePassword(context),
                    ),
                    Divider(height: 1, indent: 56, color: hairline(context)),
                    ListTile(
                      leading: _icon(Icons.key_rounded, cs.primary),
                      title: Text('Rotation du jeton CLI', style: t.titleSmall),
                      subtitle: Text(
                        Hosting.instance.maskedToken,
                        style: t.labelSmall?.copyWith(
                          fontFamily: 'monospace',
                          color: subtleText(context),
                        ),
                      ),
                      trailing: TextButton(
                        onPressed: () {
                          HapticFeedback.mediumImpact();
                          Hosting.instance.regenerateToken();
                          vault.recordTokenRotation();
                          toast(context, 'Nouveau jeton CLI chiffré généré');
                        },
                        child: const Text('Régénérer'),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // --- Protection de session ---
              Text('Protection de session', style: t.titleMedium),
              const SizedBox(height: 8),
              Panel(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    ListTile(
                      leading: _icon(Icons.timer_outlined, cs.primary),
                      title:
                          Text('Verrouillage automatique', style: t.titleSmall),
                      subtitle: Text(
                        _autoLockLabel(vault.autoLockMinutes),
                        style: t.labelSmall
                            ?.copyWith(color: subtleText(context)),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => _pickAutoLock(context),
                    ),
                    Divider(height: 1, indent: 56, color: hairline(context)),
                    SwitchListTile.adaptive(
                      secondary: _icon(Icons.lock_clock_rounded, cs.primary),
                      title: Text('Effacer le presse-papiers (30 s)',
                          style: t.titleSmall),
                      subtitle: Text(
                        'Supprime automatiquement les secrets copiés',
                        style: t.labelSmall
                            ?.copyWith(color: subtleText(context)),
                      ),
                      value: vault.clipboardAutoClear,
                      onChanged: vault.setClipboardAutoClear,
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // --- Journal d'audit ---
              Text('Journal d\'audit sécurité', style: t.titleMedium),
              const SizedBox(height: 8),
              Panel(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                child: vault.auditLog.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: Center(
                          child: Text(
                            'Aucun événement enregistré',
                            style: t.bodySmall
                                ?.copyWith(color: subtleText(context)),
                          ),
                        ),
                      )
                    : Column(
                        children: [
                          for (var i = 0;
                              i < vault.auditLog.take(12).length;
                              i++) ...[
                            if (i > 0)
                              Divider(height: 1, color: hairline(context)),
                            _auditRow(context, vault.auditLog[i]),
                          ],
                        ],
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  String _autoLockLabel(int minutes) => switch (minutes) {
        0 => 'Immédiat dès le passage en arrière-plan',
        1 => 'Après 1 minute d\'inactivité',
        5 => 'Après 5 minutes d\'inactivité',
        _ => 'Manuel uniquement',
      };

  Widget _icon(IconData icon, Color color) => Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(11),
        ),
        child: Icon(icon, size: 19, color: color),
      );

  Widget _pill(BuildContext context, String label, bool active) {
    final c = active ? kGreen : subtleText(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            active ? Icons.check_rounded : Icons.remove_rounded,
            size: 13,
            color: c,
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: c,
                  fontSize: 11,
                ),
          ),
        ],
      ),
    );
  }

  Widget _auditRow(BuildContext context, SecurityEvent e) {
    final t = Theme.of(context).textTheme;
    final color = e.warning ? kAmber : kGreen;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Icon(
            e.warning ? Icons.warning_amber_rounded : Icons.shield_outlined,
            size: 17,
            color: color,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              e.detail,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: t.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            ago(e.at),
            style: t.labelSmall?.copyWith(color: subtleText(context)),
          ),
        ],
      ),
    );
  }

  void _pickAutoLock(BuildContext context) {
    final vault = SecurityVault.instance;
    const options = [
      (0, 'Immédiat', 'Verrouille dès que vous quittez l\'app'),
      (1, '1 minute', 'Recommandé au quotidien'),
      (5, '5 minutes', 'Confortable sur appareil personnel'),
      (-1, 'Manuel uniquement', 'Verrouillage via le bouton cadenas'),
    ];
    sheet<void>(
      context,
      (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Verrouillage automatique',
                style: Theme.of(ctx).textTheme.titleLarge),
            const SizedBox(height: 10),
            for (final (mins, title, sub) in options)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(title),
                subtitle: Text(sub),
                trailing: vault.autoLockMinutes == mins
                    ? Icon(Icons.check_circle_rounded,
                        color: Theme.of(ctx).colorScheme.primary)
                    : null,
                onTap: () {
                  HapticFeedback.selectionClick();
                  vault.setAutoLockMinutes(mins);
                  Navigator.pop(ctx);
                },
              ),
          ],
        ),
      ),
    );
  }

  void _openEnableTotp(BuildContext context) {
    sheet<void>(context, (_) => _EnableTotpSheet(parentContext: context));
  }

  void _openDisableTotp(BuildContext context) {
    sheet<void>(context, (_) => _DisableTotpSheet(parentContext: context));
  }

  void _openChangePassword(BuildContext context) {
    sheet<void>(context, (_) => _ChangePasswordSheet(parentContext: context));
  }
}

class _EnableTotpSheet extends StatefulWidget {
  final BuildContext parentContext;
  const _EnableTotpSheet({required this.parentContext});

  @override
  State<_EnableTotpSheet> createState() => _EnableTotpSheetState();
}

class _EnableTotpSheetState extends State<_EnableTotpSheet> {
  final String _secret = generateTotpSecret();
  final _codeCtrl = TextEditingController();
  String? _error;
  List<String>? _recoveryCodes;

  @override
  void dispose() {
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _verifyAndEnable() async {
    final codes = await SecurityVault.instance.enableTotp(
      secret: _secret,
      verificationCode: _codeCtrl.text.trim(),
    );
    if (!mounted) return;
    if (codes == null) {
      setState(() => _error =
          'Code 6 chiffres invalide. Vérifiez l\'heure de votre application 2FA.');
      return;
    }
    HapticFeedback.mediumImpact();
    setState(() {
      _error = null;
      _recoveryCodes = codes;
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final uri = buildOtpAuthUri(
      secret: _secret,
      account: Hosting.instance.userEmail,
    );

    if (_recoveryCodes != null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('2FA activé · Codes de secours', style: t.titleLarge),
            const SizedBox(height: 6),
            Text(
              'Conservez ces 8 codes à usage unique en lieu sûr. Ils ne seront affichés qu\'une seule fois.',
              style: t.bodySmall?.copyWith(color: subtleText(context)),
            ),
            const SizedBox(height: 14),
            Panel(
              padding: const EdgeInsets.all(14),
              child: Wrap(
                spacing: 12,
                runSpacing: 8,
                children: [
                  for (final c in _recoveryCodes!)
                    Text(
                      c,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => copy(
                      context,
                      _recoveryCodes!.join('\n'),
                      what: 'Codes de secours',
                      secret: true,
                    ),
                    icon: const Icon(Icons.content_copy_rounded, size: 17),
                    label: const Text('Copier'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: GradientButton(
                    label: 'Terminer',
                    icon: Icons.check_rounded,
                    onPressed: () => Navigator.pop(context),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Activer le 2FA (TOTP)', style: t.titleLarge),
          const SizedBox(height: 6),
          Text(
            '1. Ajoutez cette clé secrète dans Google Authenticator, Authy ou 1Password (clé basée sur le temps, 30 s).',
            style: t.bodySmall?.copyWith(color: subtleText(context)),
          ),
          const SizedBox(height: 12),
          Panel(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _secret,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Copier la clé',
                      icon: const Icon(Icons.content_copy_rounded, size: 18),
                      onPressed: () => copy(
                        context,
                        _secret,
                        what: 'Clé TOTP',
                        secret: true,
                      ),
                    ),
                  ],
                ),
                TextButton.icon(
                  onPressed: () => copy(
                    context,
                    uri,
                    what: 'Lien otpauth',
                    secret: true,
                  ),
                  icon: const Icon(Icons.link_rounded, size: 16),
                  label: const Text('Copier le lien otpauth://'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(
            '2. Saisissez le code à 6 chiffres généré par votre application :',
            style: t.bodySmall?.copyWith(color: subtleText(context)),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _codeCtrl,
            keyboardType: TextInputType.number,
            maxLength: 6,
            onChanged: (_) => setState(() => _error = null),
            onSubmitted: (_) => _verifyAndEnable(),
            decoration: InputDecoration(
              hintText: '123456',
              errorText: _error,
              counterText: '',
              filled: true,
              fillColor: cardColor(context),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: hairline(context)),
              ),
            ),
          ),
          const SizedBox(height: 14),
          GradientButton(
            label: 'Vérifier et activer le 2FA',
            icon: Icons.verified_user_rounded,
            onPressed: _verifyAndEnable,
          ),
        ],
      ),
    );
  }
}

class _DisableTotpSheet extends StatefulWidget {
  final BuildContext parentContext;
  const _DisableTotpSheet({required this.parentContext});

  @override
  State<_DisableTotpSheet> createState() => _DisableTotpSheetState();
}

class _DisableTotpSheetState extends State<_DisableTotpSheet> {
  final _passCtrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final ok = await SecurityVault.instance.disableTotp(_passCtrl.text);
    if (!mounted) return;
    if (!ok) {
      setState(() => _error = 'Mot de passe maître incorrect.');
      return;
    }
    Navigator.pop(context);
    if (widget.parentContext.mounted) {
      toast(widget.parentContext, '2FA désactivé');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Désactiver le 2FA',
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 6),
          Text(
            'Confirmez votre mot de passe maître pour retirer la double authentification.',
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: subtleText(context)),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _passCtrl,
            obscureText: true,
            onSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              labelText: 'Mot de passe maître',
              errorText: _error,
              filled: true,
              fillColor: cardColor(context),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: hairline(context)),
              ),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: kRed),
              onPressed: _submit,
              child: const Text('Confirmer la désactivation'),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChangePasswordSheet extends StatefulWidget {
  final BuildContext parentContext;
  const _ChangePasswordSheet({required this.parentContext});

  @override
  State<_ChangePasswordSheet> createState() => _ChangePasswordSheetState();
}

class _ChangePasswordSheetState extends State<_ChangePasswordSheet> {
  final _oldCtrl = TextEditingController();
  final _newCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _oldCtrl.dispose();
    _newCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final policy = PasswordPolicy.evaluate(_newCtrl.text);
    if (!policy.isValid) {
      setState(() => _error =
          'Nouveau mot de passe trop faible (8+ car., majuscule, minuscule, chiffre).');
      return;
    }
    if (_newCtrl.text != _confirmCtrl.text) {
      setState(() => _error = 'La confirmation ne correspond pas.');
      return;
    }
    final ok = await SecurityVault.instance.changePassword(
      currentPassword: _oldCtrl.text,
      newPassword: _newCtrl.text,
    );
    if (!mounted) return;
    if (!ok) {
      setState(() => _error = 'Mot de passe actuel incorrect.');
      return;
    }
    Navigator.pop(context);
    if (widget.parentContext.mounted) {
      toast(widget.parentContext, 'Mot de passe maître mis à jour');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Changer le mot de passe',
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 14),
          TextField(
            controller: _oldCtrl,
            obscureText: true,
            decoration: InputDecoration(
              labelText: 'Mot de passe actuel',
              filled: true,
              fillColor: cardColor(context),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: hairline(context)),
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _newCtrl,
            obscureText: true,
            decoration: InputDecoration(
              labelText: 'Nouveau mot de passe fort',
              filled: true,
              fillColor: cardColor(context),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: hairline(context)),
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _confirmCtrl,
            obscureText: true,
            onSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              labelText: 'Confirmer le nouveau mot de passe',
              errorText: _error,
              filled: true,
              fillColor: cardColor(context),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: hairline(context)),
              ),
            ),
          ),
          const SizedBox(height: 16),
          GradientButton(
            label: 'Mettre à jour',
            icon: Icons.check_rounded,
            onPressed: _submit,
          ),
        ],
      ),
    );
  }
}
