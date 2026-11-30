import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data.dart' show AppState, formatCount;
import '../hosting.dart';
import '../main.dart' show markOnboardingSeen;
import '../theme.dart';
import '../ui.dart';
import '../widgets.dart';
import 'explore.dart';

/// Profil développeur Nimbus : identité éditable, chiffres en direct, clé CLI,
/// préférences persistées, sécurité 2FA, catalogue et mentions légales.
class ProfileScreen extends StatefulWidget {
  final VoidCallback onUsage;
  const ProfileScreen({super.key, required this.onUsage});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _showToken = false;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final h = Hosting.instance;

    return ListenableBuilder(
      listenable: h,
      builder: (context, _) {
        final totalDeploys =
            h.projects.fold<int>(0, (a, p) => a + p.deployments.length);
        final reg = regions.firstWhere((r) => r.$1 == h.defaultRegion,
            orElse: () => regions.first);
        final initial =
            h.userName.trim().isNotEmpty ? h.userName.trim()[0].toUpperCase() : 'N';

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
          children: [
            Text('Profil', style: t.headlineSmall),
            const SizedBox(height: 14),

            // --- Identité (éditable) ---
            Panel(
              padding: const EdgeInsets.all(16),
              onTap: () => _openEditProfile(context),
              child: Row(
                children: [
                  Container(
                    width: 58,
                    height: 58,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [kBrand, kCyan],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    child: Text(
                      initial,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                h.userName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: t.titleLarge,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Icon(Icons.edit_outlined,
                                size: 15, color: subtleText(context)),
                          ],
                        ),
                        Text(
                          h.userEmail,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.bodySmall
                              ?.copyWith(color: subtleText(context)),
                        ),
                        const SizedBox(height: 7),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 9, vertical: 3),
                              decoration: BoxDecoration(
                                color: kGreen.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.verified_rounded,
                                      size: 13, color: kGreen),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Vérifié',
                                    style:
                                        t.labelSmall?.copyWith(color: kGreen),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 9, vertical: 3),
                              decoration: BoxDecoration(
                                color: cs.primaryContainer,
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                'Offre ${h.plan.name}',
                                style:
                                    t.labelSmall?.copyWith(color: cs.primary),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // --- Statistiques en direct ---
            Row(
              children: [
                _stat(context, '${h.projects.length}', 'projets',
                    Icons.dns_rounded),
                const SizedBox(width: 10),
                _stat(context, '$totalDeploys', 'déploiements',
                    Icons.rocket_launch_rounded),
                const SizedBox(width: 10),
                _stat(context, formatCount(h.requests24h), 'req / 24 h',
                    Icons.show_chart_rounded),
              ],
            ),

            const SizedBox(height: 14),

            // --- Clé API / CLI ---
            Panel(
              padding: const EdgeInsets.all(14),
              onTap: () => copy(context, h.cliToken, what: 'Jeton CLI'),
              child: Row(
                children: [
                  _iconBox(Icons.terminal_rounded, cs.primary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Jeton CLI Nimbus', style: t.titleSmall),
                        const SizedBox(height: 2),
                        Text(
                          _showToken ? h.cliToken : h.maskedToken,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.labelSmall?.copyWith(
                            fontFamily: 'monospace',
                            color: subtleText(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: _showToken ? 'Masquer' : 'Afficher',
                    visualDensity: VisualDensity.compact,
                    icon: Icon(
                      _showToken
                          ? Icons.visibility_off_rounded
                          : Icons.visibility_rounded,
                      size: 18,
                      color: subtleText(context),
                    ),
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      setState(() => _showToken = !_showToken);
                    },
                  ),
                  Icon(Icons.content_copy_rounded,
                      size: 18, color: cs.primary),
                ],
              ),
            ),

            // --- Préférences ---
            _section(context, 'Préférences'),
            Panel(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  ValueListenableBuilder<ThemeMode>(
                    valueListenable: themeController,
                    builder: (context, mode, _) => _switchRow(
                      context,
                      Icons.dark_mode_rounded,
                      'Thème sombre',
                      'Interface console nuit',
                      mode == ThemeMode.dark,
                      (v) => setThemeMode(v ? ThemeMode.dark : ThemeMode.light),
                    ),
                  ),
                  Divider(height: 1, indent: 56, color: hairline(context)),
                  _switchRow(
                    context,
                    Icons.notifications_rounded,
                    'Notifications de build',
                    'Alertes de succès et d\'échec',
                    h.buildNotifications,
                    h.setBuildNotifications,
                  ),
                  Divider(height: 1, indent: 56, color: hairline(context)),
                  _switchRow(
                    context,
                    Icons.trending_up_rounded,
                    'Alertes de trafic',
                    'Prévenir en cas de pic inhabituel',
                    h.trafficAlerts,
                    h.setTrafficAlerts,
                  ),
                  Divider(height: 1, indent: 56, color: hairline(context)),
                  _navRow(
                    context,
                    Icons.public_rounded,
                    'Région par défaut',
                    '${reg.$3} ${reg.$2} (${reg.$1})',
                    onTap: () => _pickRegion(context),
                  ),
                ],
              ),
            ),

            // --- Compte & Outils ---
            _section(context, 'Compte & Outils'),
            Panel(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  _navRow(
                    context,
                    Icons.credit_card_rounded,
                    'Offre et facturation',
                    '${h.plan.name} · ${h.plan.monthly == 0 ? 'Gratuit' : '${h.plan.monthly} €/mois'}',
                    onTap: widget.onUsage,
                  ),
                  Divider(height: 1, indent: 56, color: hairline(context)),
                  _navRow(
                    context,
                    Icons.storefront_rounded,
                    'Catalogue d\'applications',
                    'Parcourir les apps hébergées sur Nimbus',
                    onTap: () {
                      Navigator.of(context, rootNavigator: true).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const _CatalogPage(),
                        ),
                      );
                    },
                  ),
                  Divider(height: 1, indent: 56, color: hairline(context)),
                  _navRow(
                    context,
                    Icons.shield_outlined,
                    'Sécurité & 2FA',
                    h.twoFactorEnabled
                        ? 'Authentification 2FA active · TLS 1.3'
                        : '2FA désactivée — recommandé',
                    onTap: () => _openSecuritySheet(context),
                  ),
                ],
              ),
            ),

            // --- Application & Légal ---
            _section(context, 'Application'),
            Panel(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  _navRow(
                    context,
                    Icons.policy_outlined,
                    'Confidentialité & Conditions',
                    'Données locales, licences et mentions légales',
                    onTap: () => _openLegalSheet(context),
                  ),
                  Divider(height: 1, indent: 56, color: hairline(context)),
                  _navRow(
                    context,
                    Icons.play_circle_outline_rounded,
                    'Revoir la présentation',
                    'Relancer les écrans de bienvenue',
                    onTap: () => markOnboardingSeen(false),
                  ),
                  Divider(height: 1, indent: 56, color: hairline(context)),
                  _navRow(
                    context,
                    Icons.restart_alt_rounded,
                    'Réinitialiser les données',
                    'Restaurer l\'espace Nimbus par défaut',
                    iconColor: kRed,
                    onTap: () => _confirmReset(context),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),
            Center(
              child: Text(
                'Nimbus Cloud v1.0.0 · 42 PoP actifs',
                style: t.labelSmall?.copyWith(color: subtleText(context)),
              ),
            ),
          ],
        );
      },
    );
  }

  void _openEditProfile(BuildContext context) {
    sheet<void>(
      context,
      (_) => _EditProfileSheet(parentContext: context),
    );
  }

  void _pickRegion(BuildContext context) {
    final h = Hosting.instance;
    sheet<void>(
      context,
      (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Région par défaut',
                style: Theme.of(ctx).textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              'Utilisée automatiquement pour vos nouveaux déploiements.',
              style: Theme.of(ctx)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: subtleText(ctx)),
            ),
            const SizedBox(height: 12),
            for (final r in regions)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Text(r.$3, style: const TextStyle(fontSize: 22)),
                title: Text(r.$2),
                subtitle: Text(r.$1,
                    style: const TextStyle(fontFamily: 'monospace')),
                trailing: h.defaultRegion == r.$1
                    ? Icon(Icons.check_circle_rounded,
                        color: Theme.of(ctx).colorScheme.primary)
                    : null,
                onTap: () {
                  HapticFeedback.selectionClick();
                  h.setDefaultRegion(r.$1);
                  Navigator.pop(ctx);
                  toast(context, 'Région par défaut : ${r.$2}');
                },
              ),
          ],
        ),
      ),
    );
  }

  void _openSecuritySheet(BuildContext context) {
    final h = Hosting.instance;
    sheet<void>(
      context,
      (ctx) => ListenableBuilder(
        listenable: h,
        builder: (ctx, _) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Sécurité & 2FA',
                  style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: 6),
              Text(
                'Protégez l\'accès à vos déploiements et à vos variables secrètes.',
                style: Theme.of(ctx)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: subtleText(ctx)),
              ),
              const SizedBox(height: 14),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Authentification à deux facteurs (2FA)'),
                subtitle: const Text('Clé matérielle ou application TOTP'),
                value: h.twoFactorEnabled,
                onChanged: (v) {
                  HapticFeedback.selectionClick();
                  h.setTwoFactor(v);
                },
              ),
              const Divider(height: 20),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Jeton CLI actif',
                            style: Theme.of(ctx).textTheme.titleSmall),
                        const SizedBox(height: 2),
                        Text(
                          h.maskedToken,
                          style: const TextStyle(
                              fontFamily: 'monospace', fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: () {
                      HapticFeedback.mediumImpact();
                      h.regenerateToken();
                      toast(context, 'Nouveau jeton CLI généré',
                          icon: Icons.key_rounded);
                    },
                    icon: const Icon(Icons.refresh_rounded, size: 17),
                    label: const Text('Régénérer'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openLegalSheet(BuildContext context) {
    final t = Theme.of(context).textTheme;
    sheet<void>(
      context,
      (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Confidentialité & Mentions', style: t.titleLarge),
            const SizedBox(height: 12),
            Text('Politique de confidentialité', style: t.titleSmall),
            const SizedBox(height: 4),
            Text(
              'Nimbus stocke vos projets, préférences et variables localement '
              'sur votre appareil. Aucune donnée personnelle n\'est vendue ni '
              'partagée avec des tiers publicitaires.',
              style: t.bodySmall?.copyWith(color: subtleText(ctx)),
            ),
            const SizedBox(height: 14),
            Text('Conditions d\'utilisation', style: t.titleSmall),
            const SizedBox(height: 4),
            Text(
              'Les déploiements, domaines et certificats SSL respectent les '
              'standards TLS 1.3. Vous pouvez supprimer vos projets ou '
              'réinitialiser vos données à tout moment.',
              style: t.bodySmall?.copyWith(color: subtleText(ctx)),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  showLicensePage(
                    context: context,
                    applicationName: 'Nimbus',
                    applicationVersion: '1.0.0',
                  );
                },
                icon: const Icon(Icons.description_outlined, size: 18),
                label: const Text('Licences open source'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmReset(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Réinitialiser Nimbus ?'),
        content: const Text(
          'Tous vos projets ajoutés, domaines, variables et préférences seront remis à leur état initial.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Annuler'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kRed),
            onPressed: () {
              Navigator.pop(c);
              Hosting.instance.resetDemo();
              AppState.instance.reset();
              toast(context, 'Espace Nimbus réinitialisé');
            },
            child: const Text('Réinitialiser'),
          ),
        ],
      ),
    );
  }

  Widget _stat(
      BuildContext context, String value, String label, IconData icon) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return Expanded(
      child: Panel(
        padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 6),
        child: Column(
          children: [
            Icon(icon, size: 17, color: cs.primary),
            const SizedBox(height: 6),
            Text(value, style: t.titleMedium?.merge(tabular)),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: t.labelSmall?.copyWith(color: subtleText(context)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _section(BuildContext context, String title) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
        child: Text(title, style: Theme.of(context).textTheme.titleMedium),
      );

  Widget _iconBox(IconData icon, Color color) => Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(11),
        ),
        child: Icon(icon, size: 19, color: color),
      );

  Widget _switchRow(BuildContext context, IconData icon, String title,
      String sub, bool value, ValueChanged<bool> onChanged) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          _iconBox(icon, cs.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: t.titleSmall),
                Text(sub,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.labelSmall?.copyWith(color: subtleText(context))),
              ],
            ),
          ),
          Switch.adaptive(value: value, onChanged: onChanged),
        ],
      ),
    );
  }

  Widget _navRow(
    BuildContext context,
    IconData icon,
    String title,
    String sub, {
    required VoidCallback onTap,
    Color? iconColor,
  }) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return Pressable(
      radius: BorderRadius.circular(18),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            _iconBox(icon, iconColor ?? cs.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: t.titleSmall),
                  if (sub.isNotEmpty)
                    Text(sub,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.labelSmall
                            ?.copyWith(color: subtleText(context))),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded,
                size: 20, color: subtleText(context)),
          ],
        ),
      ),
    );
  }
}

/// Page enveloppant ExploreScreen avec gestion propre du cycle de vie du ValueNotifier.
class _CatalogPage extends StatefulWidget {
  const _CatalogPage();

  @override
  State<_CatalogPage> createState() => _CatalogPageState();
}

class _CatalogPageState extends State<_CatalogPage> {
  final ValueNotifier<String> _category = ValueNotifier<String>('Tout');

  @override
  void dispose() {
    _category.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Catalogue Nimbus')),
      body: ExploreScreen(
        category: _category,
        onPublish: () => Navigator.pop(context),
      ),
    );
  }
}

class _EditProfileSheet extends StatefulWidget {
  final BuildContext parentContext;
  const _EditProfileSheet({required this.parentContext});

  @override
  State<_EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends State<_EditProfileSheet> {
  late final TextEditingController _nameCtrl =
      TextEditingController(text: Hosting.instance.userName);
  late final TextEditingController _emailCtrl =
      TextEditingController(text: Hosting.instance.userEmail);
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    super.dispose();
  }

  void _save() {
    final name = _nameCtrl.text.trim();
    final email = _emailCtrl.text.trim();
    if (name.length < 2) {
      setState(() => _error = 'Entrez un nom d\'au moins 2 caractères.');
      return;
    }
    if (!email.contains('@') || !email.contains('.')) {
      setState(() => _error = 'Entrez une adresse e-mail valide.');
      return;
    }
    Hosting.instance.updateProfile(name: name, email: email);
    Navigator.pop(context);
    if (widget.parentContext.mounted) {
      toast(widget.parentContext, 'Profil mis à jour');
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
          Text('Modifier le profil',
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 14),
          TextField(
            controller: _nameCtrl,
            textCapitalization: TextCapitalization.words,
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
            decoration: InputDecoration(
              labelText: 'Nom affiché',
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
            controller: _emailCtrl,
            keyboardType: TextInputType.emailAddress,
            onSubmitted: (_) => _save(),
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
            decoration: InputDecoration(
              labelText: 'Adresse e-mail',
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
            label: 'Enregistrer',
            icon: Icons.check_rounded,
            onPressed: _save,
          ),
        ],
      ),
    );
  }
}
