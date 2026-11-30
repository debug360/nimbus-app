import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../hosting.dart';
import '../theme.dart';
import '../ui.dart';
import '../widgets.dart';
import 'project_detail.dart';

const _archivePresets = [
  ('app-release.apk', '18,4 Mo', Icons.android_rounded),
  ('site-dist.zip', '4,8 Mo', Icons.folder_zip_rounded),
  ('game-wasm.zip', '31,2 Mo', Icons.sports_esports_rounded),
];

/// Assistant de déploiement : source → type → configuration & région → suivi en direct.
class DeployScreen extends StatefulWidget {
  final VoidCallback onDeployed;
  const DeployScreen({super.key, required this.onDeployed});

  @override
  State<DeployScreen> createState() => _DeployScreenState();
}

class _DeployScreenState extends State<DeployScreen>
    with AutomaticKeepAliveClientMixin {
  int _source = 0; // 0 Git, 1 APK / Archive
  ProjectKind _kind = ProjectKind.android;
  String? _selectedRegion;
  int _archiveIndex = 0;

  final _nameCtrl = TextEditingController();
  final _repoCtrl = TextEditingController();
  final _branchCtrl = TextEditingController(text: 'main');
  final _logScroll = ScrollController();

  Project? _created;
  int _lastLogLen = 0;

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _repoCtrl.dispose();
    _branchCtrl.dispose();
    _logScroll.dispose();
    super.dispose();
  }

  String get _region => _selectedRegion ?? Hosting.instance.defaultRegion;

  String get _slug => slugify(_nameCtrl.text);

  String get _effectiveRepo {
    if (_source == 1) {
      return 'archive/${_archivePresets[_archiveIndex].$1}';
    }
    final custom = _repoCtrl.text.trim();
    if (custom.isNotEmpty) return custom;
    return '${Hosting.instance.userHandle}/$_slug';
  }

  void _launch() {
    FocusScope.of(context).unfocus();
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) return;
    HapticFeedback.mediumImpact();
    final branch = _source == 0 && _branchCtrl.text.trim().isNotEmpty
        ? _branchCtrl.text.trim()
        : 'release';
    final p = Hosting.instance.create(
      name,
      _kind,
      region: _region,
      repo: _effectiveRepo,
      branch: branch,
    );
    _lastLogLen = 0;
    setState(() => _created = p);
    toast(context, 'Déploiement de ${p.name} démarré',
        icon: Icons.rocket_launch_rounded);
  }

  void _reset() {
    setState(() {
      _created = null;
      _nameCtrl.clear();
      _repoCtrl.clear();
      _branchCtrl.text = 'main';
      _lastLogLen = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final created = _created;

    if (created != null) {
      return _liveCreated(context, created);
    }

    return ListenableBuilder(
      listenable: Hosting.instance,
      builder: (context, _) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
        children: [
          Text('Déployer', style: t.headlineSmall),
          const SizedBox(height: 4),
          Text(
            'Mettez en ligne une app, un site ou une API avec SSL et CDN inclus.',
            style: t.bodyMedium?.copyWith(color: subtleText(context)),
          ),
          const SizedBox(height: 18),

          // --- Source ---
          Segmented(
            items: const ['Dépôt Git', 'Importer APK / ZIP'],
            index: _source,
            onChanged: (i) => setState(() => _source = i),
          ),
          const SizedBox(height: 16),

          // --- Type de projet ---
          Text('Type de projet', style: t.titleMedium),
          const SizedBox(height: 10),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.75,
            children: [
              for (final k in ProjectKind.values) _kindCard(context, k),
            ],
          ),

          const SizedBox(height: 18),

          // --- Nom & aperçu URL ---
          Text('Nom du projet', style: t.titleMedium),
          const SizedBox(height: 8),
          TextField(
            controller: _nameCtrl,
            onChanged: (_) => setState(() {}),
            textCapitalization: TextCapitalization.words,
            decoration: _inputDeco(
              context,
              hint: 'Ex: MonApp, StudioWeb, APIFacture…',
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Icons.lock_rounded, size: 13, color: kGreen),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  'https://$_slug.nimbus.app',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.labelMedium?.copyWith(
                    color: cs.primary,
                    fontFamily: 'monospace',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  _effectiveRepo,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.labelSmall?.copyWith(color: subtleText(context)),
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // --- Configuration selon la source ---
          if (_source == 0) ...[
            Text('Dépôt & branche', style: t.titleMedium),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: TextField(
                    controller: _repoCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: _inputDeco(
                      context,
                      hint: '${Hosting.instance.userHandle}/$_slug',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _branchCtrl,
                    decoration: _inputDeco(context, hint: 'main'),
                  ),
                ),
              ],
            ),
          ] else ...[
            Text('Archive à déployer', style: t.titleMedium),
            const SizedBox(height: 8),
            for (var i = 0; i < _archivePresets.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _archiveTile(context, i),
              ),
          ],

          const SizedBox(height: 18),

          // --- Région Edge ---
          Text('Région principale', style: t.titleMedium),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final r in regions) _regionChip(context, r.$1, r.$2, r.$3),
            ],
          ),

          const SizedBox(height: 20),

          // --- Résumé infrastructure ---
          Panel(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                _specRow(context, Icons.bolt_rounded, 'Framework détecté',
                    _kind.framework),
                Divider(height: 18, color: hairline(context)),
                _specRow(context, Icons.public_rounded, 'Réseau',
                    'CDN mondial · 42 PoP + Brotli'),
                Divider(height: 18, color: hairline(context)),
                _specRow(context, Icons.lock_rounded, 'Sécurité',
                    'TLS 1.3 automatique · DDoS inclus'),
              ],
            ),
          ),

          const SizedBox(height: 22),

          GradientButton(
            label: 'Déployer maintenant',
            icon: Icons.rocket_launch_rounded,
            onPressed: _nameCtrl.text.trim().isNotEmpty ? _launch : null,
          ),
        ],
      ),
    );
  }

  InputDecoration _inputDeco(BuildContext context, {required String hint}) {
    final cs = Theme.of(context).colorScheme;
    return InputDecoration(
      hintText: hint,
      filled: true,
      fillColor: cardColor(context),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: hairline(context)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: hairline(context)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: cs.primary, width: 1.4),
      ),
    );
  }

  Widget _archiveTile(BuildContext context, int i) {
    final active = _archiveIndex == i;
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final (file, size, icon) = _archivePresets[i];
    return Pressable(
      radius: BorderRadius.circular(16),
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() {
          _archiveIndex = i;
          if (_nameCtrl.text.trim().isEmpty) {
            _nameCtrl.text = file.split('.').first;
          }
        });
      },
      child: AnimatedContainer(
        duration: D.ui,
        curve: E.out,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: active
              ? cs.primaryContainer.withValues(alpha: 0.55)
              : cardColor(context),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: active ? cs.primary : hairline(context),
            width: active ? 1.4 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(icon,
                size: 20, color: active ? cs.primary : subtleText(context)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(file, style: t.titleSmall),
                  Text(size,
                      style: t.labelSmall?.copyWith(color: subtleText(context))),
                ],
              ),
            ),
            Icon(
              active
                  ? Icons.check_circle_rounded
                  : Icons.radio_button_unchecked_rounded,
              size: 19,
              color: active ? cs.primary : subtleText(context),
            ),
          ],
        ),
      ),
    );
  }

  Widget _kindCard(BuildContext context, ProjectKind k) {
    final active = _kind == k;
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    return Pressable(
      radius: BorderRadius.circular(18),
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _kind = k);
      },
      child: AnimatedContainer(
        duration: D.ui,
        curve: E.out,
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: active
              ? cs.primaryContainer.withValues(alpha: 0.65)
              : cardColor(context),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: active ? cs.primary : hairline(context),
            width: active ? 1.5 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              children: [
                Icon(k.icon,
                    size: 20,
                    color: active ? cs.primary : subtleText(context)),
                const Spacer(),
                if (active)
                  Icon(Icons.check_circle_rounded,
                      size: 17, color: cs.primary),
              ],
            ),
            const SizedBox(height: 8),
            Text(k.label, style: t.titleSmall, maxLines: 1),
            Text(
              k.framework,
              style: t.labelSmall?.copyWith(color: subtleText(context)),
              maxLines: 1,
            ),
          ],
        ),
      ),
    );
  }

  Widget _regionChip(
      BuildContext context, String code, String city, String flag) {
    final active = _region == code;
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    return Pressable(
      radius: BorderRadius.circular(14),
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _selectedRegion = code);
      },
      child: AnimatedContainer(
        duration: D.ui,
        curve: E.out,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: active ? cs.primary : cardColor(context),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: active ? cs.primary : hairline(context)),
        ),
        child: Text(
          '$flag $city ($code)',
          style: t.labelMedium?.copyWith(
            color: active ? Colors.white : cs.onSurface,
          ),
        ),
      ),
    );
  }

  Widget _specRow(
      BuildContext context, IconData icon, String k, String v) {
    final t = Theme.of(context).textTheme;
    return Row(
      children: [
        Icon(icon, size: 17, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: 10),
        Text(k, style: t.bodySmall?.copyWith(color: subtleText(context))),
        const Spacer(),
        Text(v, style: t.labelMedium),
      ],
    );
  }

  // --- Vue de suivi en direct juste après le lancement ---
  Widget _liveCreated(BuildContext context, Project p) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;

    return ListenableBuilder(
      listenable: Hosting.instance,
      builder: (context, _) {
        final d = p.latest;
        final ready = d?.status == DeployStatus.ready;
        final building = d?.status == DeployStatus.building;
        final logCount = d?.logs.length ?? 0;
        if (logCount != _lastLogLen) {
          _lastLogLen = logCount;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (_logScroll.hasClients) {
              _logScroll.animateTo(
                _logScroll.position.maxScrollExtent,
                duration: D.ui,
                curve: E.out,
              );
            }
          });
        }

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
          children: [
            Row(
              children: [
                ProjectIcon(project: p, size: 50),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.name, style: t.titleLarge),
                      GestureDetector(
                        onTap: () =>
                            copy(context, 'https://${p.url}', what: p.url),
                        child: Text(
                          'https://${p.url}',
                          style: t.labelMedium?.copyWith(color: cs.primary),
                        ),
                      ),
                    ],
                  ),
                ),
                StatusPill(status: p.status),
              ],
            ),
            const SizedBox(height: 16),

            // Terminal en direct
            Container(
              height: 290,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF0C0C11),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                    color: Colors.white.withValues(alpha: 0.08)),
              ),
              child: d == null
                  ? const SizedBox.shrink()
                  : ListView.builder(
                      controller: _logScroll,
                      itemCount: d.logs.length,
                      itemBuilder: (context, i) {
                        final line = d.logs[i];
                        final color = switch (line.level) {
                          LogLevel.ok => kGreen,
                          LogLevel.warn => kAmber,
                          LogLevel.error => kRed,
                          LogLevel.cmd => kCyan,
                          LogLevel.info => const Color(0xFFD4D4D8),
                        };
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 5),
                          child: Text(
                            '${hhmmss(line.at)}  ${line.text}',
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 11.8,
                              color: color,
                            ),
                          ),
                        );
                      },
                    ),
            ),

            const SizedBox(height: 16),
            if (building && d != null) ...[
              SizedBox(
                width: double.infinity,
                child: FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(foregroundColor: kRed),
                  onPressed: () {
                    Hosting.instance.cancel(p, d);
                    toast(context, 'Déploiement annulé',
                        icon: Icons.stop_rounded);
                  },
                  icon: const Icon(Icons.stop_rounded, size: 18),
                  label: const Text('Annuler le build'),
                ),
              ),
              const SizedBox(height: 10),
            ],
            GradientButton(
              label: ready ? 'Ouvrir la console du projet' : 'Voir le projet',
              icon: Icons.open_in_new_rounded,
              onPressed: () => openProject(context, p.id),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _reset,
                    child: const Text('Nouveau projet'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      _reset();
                      widget.onDeployed();
                    },
                    child: const Text('Tous les projets'),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}
