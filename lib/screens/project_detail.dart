import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data.dart' show formatCount;
import '../hosting.dart';
import '../theme.dart';
import '../ui.dart';
import '../widgets.dart';

/// Ouvre la console détaillée d'un projet avec transition fluide ease-out.
void openProject(BuildContext context, String projectId) {
  Navigator.of(context, rootNavigator: true).push(
    PageRouteBuilder<void>(
      transitionDuration: D.sheet,
      reverseTransitionDuration: D.ui,
      pageBuilder: (_, _, _) => ProjectDetailScreen(projectId: projectId),
      transitionsBuilder: (context, animation, secondary, child) {
        final curved =
            CurvedAnimation(parent: animation, curve: E.out, reverseCurve: E.out);
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween(begin: const Offset(0, 0.05), end: Offset.zero)
                .animate(curved),
            child: child,
          ),
        );
      },
    ),
  );
}

/// Ouvre la feuille de journaux de build en direct (terminal sombre).
void openLogsSheet(BuildContext context, Project project, Deployment d) {
  sheet<void>(
    context,
    (ctx) => _LogsSheet(project: project, deploymentId: d.id),
  );
}

/// Console détaillée d'un projet : Aperçu, Déploiements/Logs, Domaines/SSL, Variables.
class ProjectDetailScreen extends StatefulWidget {
  final String projectId;
  const ProjectDetailScreen({super.key, required this.projectId});

  @override
  State<ProjectDetailScreen> createState() => _ProjectDetailScreenState();
}

class _ProjectDetailScreenState extends State<ProjectDetailScreen> {
  int _tab = 0; // 0 Aperçu, 1 Déploiements, 2 Domaines, 3 Variables
  final Set<String> _revealed = {};
  final Set<String> _verifying = {};

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final h = Hosting.instance;

    return ListenableBuilder(
      listenable: h,
      builder: (context, _) {
        final matches = h.projects.where((p) => p.id == widget.projectId);
        if (matches.isEmpty) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: Text('Projet supprimé')),
          );
        }
        final p = matches.first;
        final building = p.status == DeployStatus.building;

        return Scaffold(
          appBar: AppBar(
            titleSpacing: 0,
            title: Row(
              children: [
                ProjectIcon(project: p, size: 32),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    p.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.titleMedium,
                  ),
                ),
              ],
            ),
            actions: [
              Pressable(
                radius: BorderRadius.circular(12),
                onTap: building
                    ? null
                    : () {
                        HapticFeedback.mediumImpact();
                        final dep = h.deploy(p);
                        openLogsSheet(context, p, dep);
                      },
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: building
                        ? cs.surfaceContainerHighest
                        : cs.primary,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        building
                            ? Icons.hourglass_top_rounded
                            : Icons.rocket_launch_rounded,
                        size: 15,
                        color: building ? subtleText(context) : Colors.white,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        building ? 'En cours' : 'Déployer',
                        style: TextStyle(
                          color: building ? subtleText(context) : Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              PopupMenuButton<String>(
                icon: Icon(Icons.more_vert_rounded, color: cs.onSurface),
                onSelected: (v) => _onMenu(context, p, v),
                itemBuilder: (_) => [
                  const PopupMenuItem(
                    value: 'rename',
                    child: Text('Renommer le projet'),
                  ),
                  PopupMenuItem(
                    value: 'pause',
                    child: Text(p.paused
                        ? 'Reprendre le service'
                        : 'Mettre en pause'),
                  ),
                  const PopupMenuItem(
                    value: 'fail',
                    child: Text('Simuler un build échoué'),
                  ),
                  const PopupMenuDivider(),
                  const PopupMenuItem(
                    value: 'delete',
                    child: Text('Supprimer le projet',
                        style: TextStyle(color: kRed)),
                  ),
                ],
              ),
            ],
          ),
          body: Column(
            children: [
              // --- Barre d'URL + état ---
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: Row(
                  children: [
                    StatusPill(
                      status: p.status,
                      label: p.paused ? 'En pause' : null,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Pressable(
                        radius: BorderRadius.circular(10),
                        onTap: () =>
                            copy(context, 'https://${p.url}', what: p.url),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 4),
                          child: Row(
                            children: [
                              const Icon(Icons.lock_rounded,
                                  size: 13, color: kGreen),
                              const SizedBox(width: 5),
                              Expanded(
                                child: Text(
                                  'https://${p.url}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: t.labelMedium
                                      ?.copyWith(color: cs.primary),
                                ),
                              ),
                              Icon(Icons.content_copy_rounded,
                                  size: 13, color: subtleText(context)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // --- Navigation segmentée ---
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Segmented(
                  items: const [
                    'Aperçu',
                    'Builds',
                    'Domaines',
                    'Variables',
                  ],
                  index: _tab,
                  onChanged: (i) => setState(() => _tab = i),
                ),
              ),
              const SizedBox(height: 12),

              // --- Contenu ---
              Expanded(
                child: switch (_tab) {
                  0 => _overview(context, p),
                  1 => _deployments(context, p),
                  2 => _domains(context, p),
                  _ => _envVars(context, p),
                },
              ),
            ],
          ),
        );
      },
    );
  }

  void _onMenu(BuildContext context, Project p, String action) {
    final h = Hosting.instance;
    if (action == 'rename') {
      sheet<void>(context, (ctx) => _RenameProjectSheet(project: p));
    } else if (action == 'pause') {
      HapticFeedback.lightImpact();
      h.togglePause(p);
      toast(context, p.paused ? '${p.name} mis en pause' : '${p.name} réactivé');
    } else if (action == 'fail') {
      final d = h.deploy(p, message: 'test: asset manquant', fail: true);
      openLogsSheet(context, p, d);
    } else if (action == 'delete') {
      showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text('Supprimer ${p.name} ?'),
          content: const Text(
            'Les déploiements, domaines associés et variables seront définitivement retirés.',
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
                h.deleteProject(p);
                Navigator.pop(context);
                toast(context, '${p.name} supprimé',
                    icon: Icons.delete_outline_rounded);
              },
              child: const Text('Supprimer'),
            ),
          ],
        ),
      );
    }
  }

  // -------------------------------------------------------------------------
  // 1. APERÇU
  // -------------------------------------------------------------------------

  Widget _overview(BuildContext context, Project p) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final live = p.live;
    final reg = regions.firstWhere((r) => r.$1 == p.region,
        orElse: () => regions.first);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        if (live != null)
          Panel(
            onTap: () => openLogsSheet(context, p, live),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text('Déploiement en production', style: t.titleSmall),
                    const Spacer(),
                    StatusPill(status: live.status),
                  ],
                ),
                const SizedBox(height: 10),
                Text(live.message, style: t.titleMedium),
                const SizedBox(height: 6),
                Row(
                  children: [
                    _tag(context, live.commit, mono: true),
                    const SizedBox(width: 6),
                    _tag(context, live.branch),
                    const Spacer(),
                    Text(
                      '${secs(live.duration)} · ${ago(live.at)}',
                      style: t.labelSmall
                          ?.merge(tabular)
                          .copyWith(color: subtleText(context)),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(Icons.terminal_rounded, size: 15, color: cs.primary),
                    const SizedBox(width: 6),
                    Text(
                      'Voir les journaux de build',
                      style: t.labelMedium?.copyWith(color: cs.primary),
                    ),
                    const Spacer(),
                    Icon(Icons.chevron_right_rounded,
                        size: 18, color: cs.primary),
                  ],
                ),
              ],
            ),
          ),

        const SizedBox(height: 12),

        // Trafic 24h
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text('Requêtes · 24 h', style: t.titleMedium),
                  ),
                  Text(
                    '${formatCount(p.requests24h)} total',
                    style: t.labelMedium
                        ?.merge(tabular)
                        .copyWith(color: cs.primary),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              AreaChart(
                values: p.traffic,
                color: p.gradient.first,
                height: 132,
                label: (i, v) =>
                    '${i.toString().padLeft(2, '0')} h · ${formatCount(v.round())} req/h',
              ),
            ],
          ),
        ),

        const SizedBox(height: 12),

        // Ressources
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Ressources du projet', style: t.titleMedium),
              const SizedBox(height: 14),
              Meter(
                label: 'Stockage',
                used: p.storageMb / 1024,
                total: Hosting.instance.plan.storageGb.toDouble(),
                unit: 'Go',
                icon: Icons.sd_storage_rounded,
              ),
              const SizedBox(height: 14),
              Meter(
                label: 'Bande passante',
                used: p.bandwidthGb.toDouble(),
                total: Hosting.instance.plan.bandwidthGb.toDouble(),
                unit: 'Go',
                icon: Icons.swap_vert_rounded,
              ),
            ],
          ),
        ),

        const SizedBox(height: 12),

        // Infos techniques
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Configuration', style: t.titleMedium),
              const SizedBox(height: 10),
              _infoRow(context, 'Framework', p.kind.framework),
              Divider(height: 1, color: hairline(context)),
              _infoRow(context, 'Type', p.kind.label),
              Divider(height: 1, color: hairline(context)),
              _infoRow(context, 'Région', '${reg.$3} ${reg.$2} (${reg.$1})'),
              Divider(height: 1, color: hairline(context)),
              _infoRow(context, 'Dépôt Git', p.repo),
            ],
          ),
        ),
      ],
    );
  }

  Widget _infoRow(BuildContext context, String k, String v) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Text(k, style: t.bodySmall?.copyWith(color: subtleText(context))),
          const Spacer(),
          Text(v, style: t.titleSmall),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------------
  // 2. DÉPLOIEMENTS
  // -------------------------------------------------------------------------

  Widget _deployments(BuildContext context, Project p) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final h = Hosting.instance;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        for (var i = 0; i < p.deployments.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: StaggerIn(
              index: i,
              child: Builder(builder: (context) {
                final d = p.deployments[i];
                return Panel(
                  padding: const EdgeInsets.all(14),
                  onTap: () => openLogsSheet(context, p, d),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          StatusDot(status: d.status, size: 8),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              d.message,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: t.titleSmall,
                            ),
                          ),
                          if (d.current)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: cs.primaryContainer,
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                'Prod',
                                style: t.labelSmall?.copyWith(
                                  color: cs.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          _tag(context, d.commit, mono: true),
                          const SizedBox(width: 6),
                          _tag(context, d.branch),
                          const Spacer(),
                          Text(
                            '${secs(d.duration)} · ${ago(d.at)}',
                            style: t.labelSmall
                                ?.merge(tabular)
                                .copyWith(color: subtleText(context)),
                          ),
                        ],
                      ),
                      if (d.status == DeployStatus.ready && !d.current) ...[
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Pressable(
                              radius: BorderRadius.circular(99),
                              onTap: () {
                                HapticFeedback.mediumImpact();
                                h.promote(p, d);
                                toast(context,
                                    'Retour arrière sur ${d.commit} effectué',
                                    icon: Icons.history_rounded);
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(
                                  color: cs.primaryContainer
                                      .withValues(alpha: 0.65),
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.history_rounded,
                                        size: 14, color: cs.primary),
                                    const SizedBox(width: 5),
                                    Text(
                                      'Promouvoir en prod',
                                      style: t.labelSmall?.copyWith(
                                        color: cs.primary,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const Spacer(),
                            Text('Journaux →',
                                style: t.labelSmall
                                    ?.copyWith(color: subtleText(context))),
                          ],
                        ),
                      ],
                    ],
                  ),
                );
              }),
            ),
          ),
      ],
    );
  }

  // -------------------------------------------------------------------------
  // 3. DOMAINES & SSL
  // -------------------------------------------------------------------------

  Widget _domains(BuildContext context, Project p) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final h = Hosting.instance;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        for (final d in p.domains)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Panel(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        d.state == DomainState.active
                            ? Icons.lock_rounded
                            : Icons.schedule_rounded,
                        size: 18,
                        color: d.state == DomainState.active ? kGreen : kAmber,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(d.name, style: t.titleSmall),
                            const SizedBox(height: 2),
                            Text(
                              d.managed
                                  ? 'Sous-domaine Nimbus · SSL automatique'
                                  : d.state == DomainState.active
                                      ? 'SSL TLS 1.3 actif · CDN mondial'
                                      : 'En attente de vérification DNS',
                              style: t.labelSmall
                                  ?.copyWith(color: subtleText(context)),
                            ),
                          ],
                        ),
                      ),
                      if (d.primary)
                        _tag(context, 'Principal')
                      else if (d.state == DomainState.active)
                        TextButton(
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          onPressed: () {
                            HapticFeedback.selectionClick();
                            h.setPrimaryDomain(p, d);
                            toast(context, '${d.name} est maintenant principal');
                          },
                          child: const Text('Principal',
                              style: TextStyle(fontSize: 12)),
                        ),
                      IconButton(
                        tooltip: 'Copier le domaine',
                        visualDensity: VisualDensity.compact,
                        icon: Icon(Icons.content_copy_rounded,
                            size: 16, color: subtleText(context)),
                        onPressed: () =>
                            copy(context, 'https://${d.name}', what: d.name),
                      ),
                      if (!d.managed)
                        IconButton(
                          tooltip: 'Retirer le domaine',
                          visualDensity: VisualDensity.compact,
                          icon: Icon(Icons.delete_outline_rounded,
                              size: 18, color: subtleText(context)),
                          onPressed: () {
                            h.removeDomain(p, d);
                            toast(context, '${d.name} retiré');
                          },
                        ),
                    ],
                  ),
                  if (d.state == DomainState.pending) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: cs.surfaceContainerHighest.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'CNAME  ${d.name}  →  cname.nimbus.app',
                              style: const TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 11.5,
                              ),
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.content_copy_rounded,
                                size: 15),
                            onPressed: () =>
                                copy(context, 'cname.nimbus.app', what: 'CNAME'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.tonalIcon(
                        onPressed: _verifying.contains(d.name)
                            ? null
                            : () async {
                                setState(() => _verifying.add(d.name));
                                await h.verifyDomain(p, d);
                                if (!mounted) return;
                                setState(() => _verifying.remove(d.name));
                                if (context.mounted) {
                                  toast(context,
                                      '${d.name} vérifié · SSL actif',
                                      icon: Icons.verified_rounded);
                                }
                              },
                        icon: _verifying.contains(d.name)
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.verified_outlined, size: 17),
                        label: Text(_verifying.contains(d.name)
                            ? 'Vérification DNS…'
                            : 'Vérifier le DNS'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        const SizedBox(height: 6),
        GradientButton(
          label: 'Ajouter un domaine personnalisé',
          icon: Icons.language_rounded,
          onPressed: () => _openAddDomain(context, p),
        ),
      ],
    );
  }

  void _openAddDomain(BuildContext context, Project p) {
    sheet<void>(
      context,
      (_) => _AddDomainSheet(project: p, parentContext: context),
    );
  }

  // -------------------------------------------------------------------------
  // 4. VARIABLES D'ENVIRONNEMENT
  // -------------------------------------------------------------------------

  Widget _envVars(BuildContext context, Project p) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final h = Hosting.instance;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        if (p.env.isEmpty)
          Panel(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Icon(Icons.key_rounded, size: 30, color: subtleText(context)),
                const SizedBox(height: 10),
                Text('Aucune variable configurée', style: t.titleSmall),
                const SizedBox(height: 4),
                Text(
                  'Ajoutez vos clés API, URL de base de données et secrets chiffrés au repos.',
                  textAlign: TextAlign.center,
                  style: t.bodySmall?.copyWith(color: subtleText(context)),
                ),
              ],
            ),
          )
        else
          for (final v in p.env)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Panel(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            v.key,
                            style: t.titleSmall?.copyWith(
                              fontFamily: 'monospace',
                              fontSize: 13,
                            ),
                          ),
                        ),
                        if (v.secret)
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: Icon(
                              _revealed.contains(v.key)
                                  ? Icons.visibility_off_rounded
                                  : Icons.visibility_rounded,
                              size: 18,
                              color: subtleText(context),
                            ),
                            onPressed: () {
                              HapticFeedback.selectionClick();
                              setState(() {
                                _revealed.contains(v.key)
                                    ? _revealed.remove(v.key)
                                    : _revealed.add(v.key);
                              });
                            },
                          ),
                        IconButton(
                          tooltip: 'Modifier',
                          visualDensity: VisualDensity.compact,
                          icon: Icon(Icons.edit_outlined,
                              size: 17, color: subtleText(context)),
                          onPressed: () =>
                              _openAddEnv(context, p, editing: v),
                        ),
                        IconButton(
                          tooltip: 'Copier la valeur',
                          visualDensity: VisualDensity.compact,
                          icon: Icon(Icons.content_copy_rounded,
                              size: 17, color: subtleText(context)),
                          onPressed: () => copy(
                            context,
                            v.value,
                            what: v.key,
                            secret: v.secret,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Supprimer',
                          visualDensity: VisualDensity.compact,
                          icon: Icon(Icons.delete_outline_rounded,
                              size: 18, color: kRed),
                          onPressed: () {
                            h.removeEnv(p, v);
                            toast(context, '${v.key} supprimée');
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      v.secret && !_revealed.contains(v.key)
                          ? '••••••••••••••••••••'
                          : v.value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 12.5,
                        color: subtleText(context),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      children: [
                        for (final target in v.targets)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: cs.primaryContainer.withValues(alpha: 0.6),
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Text(
                              target,
                              style: t.labelSmall?.copyWith(
                                  color: cs.primary, fontSize: 10.5),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        const SizedBox(height: 6),
        GradientButton(
          label: 'Ajouter une variable',
          icon: Icons.key_rounded,
          onPressed: () => _openAddEnv(context, p),
        ),
      ],
    );
  }

  void _openAddEnv(BuildContext context, Project p, {EnvVar? editing}) {
    sheet<void>(
      context,
      (_) => _EnvVarSheet(
        project: p,
        editing: editing,
        parentContext: context,
      ),
    );
  }

  Widget _tag(BuildContext context, String label, {bool mono = false}) {
    final t = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(
        label,
        style: t.labelSmall?.copyWith(
          fontFamily: mono ? 'monospace' : null,
          fontSize: 11,
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// MODALES AVEC CONTRÔLEURS PROPREMENT LIBÉRÉS + VALIDATION
// ---------------------------------------------------------------------------

class _RenameProjectSheet extends StatefulWidget {
  final Project project;
  const _RenameProjectSheet({required this.project});

  @override
  State<_RenameProjectSheet> createState() => _RenameProjectSheetState();
}

class _RenameProjectSheetState extends State<_RenameProjectSheet> {
  late final TextEditingController _ctrl =
      TextEditingController(text: widget.project.name);
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _submit() {
    final v = _ctrl.text.trim();
    if (v.length < 2) {
      setState(() => _error = 'Minimum 2 caractères requis.');
      return;
    }
    Hosting.instance.renameProject(widget.project, v);
    Navigator.pop(context);
    toast(context, 'Projet renommé en $v');
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Renommer le projet',
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 14),
          TextField(
            controller: _ctrl,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            onSubmitted: (_) => _submit(),
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
            decoration: InputDecoration(
              labelText: 'Nom du projet',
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
            onPressed: _submit,
          ),
        ],
      ),
    );
  }
}

class _AddDomainSheet extends StatefulWidget {
  final Project project;
  final BuildContext parentContext;
  const _AddDomainSheet({required this.project, required this.parentContext});

  @override
  State<_AddDomainSheet> createState() => _AddDomainSheetState();
}

class _AddDomainSheetState extends State<_AddDomainSheet> {
  final _ctrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _submit() {
    final v = _ctrl.text
        .trim()
        .toLowerCase()
        .replaceFirst(RegExp(r'^https?://'), '')
        .replaceAll('/', '');
    if (!isValidDomain(v)) {
      setState(() => _error = 'Entrez un domaine valide (ex: app.mondomaine.fr)');
      return;
    }
    final added = Hosting.instance.addDomain(widget.project, v);
    if (!added) {
      setState(() => _error = 'Ce domaine est déjà associé au projet.');
      return;
    }
    Navigator.pop(context);
    if (widget.parentContext.mounted) {
      toast(widget.parentContext, '$v ajouté · configurez le CNAME');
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
          Text('Ajouter un domaine',
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 6),
          Text(
            'Un certificat SSL Let\'s Encrypt sera émis automatiquement après vérification DNS.',
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: subtleText(context)),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _ctrl,
            autofocus: true,
            keyboardType: TextInputType.url,
            onSubmitted: (_) => _submit(),
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
            decoration: InputDecoration(
              hintText: 'app.mondomaine.fr',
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
            label: 'Ajouter',
            icon: Icons.add_rounded,
            onPressed: _submit,
          ),
        ],
      ),
    );
  }
}

class _EnvVarSheet extends StatefulWidget {
  final Project project;
  final EnvVar? editing;
  final BuildContext parentContext;
  const _EnvVarSheet({
    required this.project,
    required this.parentContext,
    this.editing,
  });

  @override
  State<_EnvVarSheet> createState() => _EnvVarSheetState();
}

class _EnvVarSheetState extends State<_EnvVarSheet> {
  late final TextEditingController _keyCtrl =
      TextEditingController(text: widget.editing?.key ?? '');
  late final TextEditingController _valCtrl =
      TextEditingController(text: widget.editing?.value ?? '');
  late bool _secret = widget.editing?.secret ?? true;
  late final Set<String> _targets = widget.editing != null
      ? Set.of(widget.editing!.targets)
      : {'Production', 'Préproduction'};
  String? _error;

  @override
  void dispose() {
    _keyCtrl.dispose();
    _valCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final k = _keyCtrl.text
        .trim()
        .toUpperCase()
        .replaceAll(RegExp(r'[^A-Z0-9_]'), '_');
    final v = _valCtrl.text.trim();
    if (k.isEmpty) {
      setState(() => _error = 'Le nom de la variable est requis.');
      return;
    }
    if (v.isEmpty) {
      setState(() => _error = 'La valeur ne peut pas être vide.');
      return;
    }
    Hosting.instance.upsertEnv(
      widget.project,
      EnvVar(
        k,
        v,
        secret: _secret,
        targets: _targets.isEmpty ? {'Production'} : Set.of(_targets),
      ),
      replacing: widget.editing,
    );
    Navigator.pop(context);
    if (widget.parentContext.mounted) {
      toast(
        widget.parentContext,
        widget.editing != null
            ? 'Variable $k mise à jour'
            : 'Variable $k enregistrée',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.editing != null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(isEdit ? 'Modifier la variable' : 'Nouvelle variable',
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 14),
          TextField(
            controller: _keyCtrl,
            textCapitalization: TextCapitalization.characters,
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
            decoration: InputDecoration(
              labelText: 'Nom (ex: API_KEY)',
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
            controller: _valCtrl,
            obscureText: _secret,
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
            decoration: InputDecoration(
              labelText: 'Valeur',
              errorText: _error,
              filled: true,
              fillColor: cardColor(context),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: hairline(context)),
              ),
            ),
          ),
          const SizedBox(height: 10),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: const Text('Chiffrer comme secret'),
            value: _secret,
            onChanged: (v) => setState(() => _secret = v),
          ),
          Wrap(
            spacing: 8,
            children: ['Production', 'Préproduction', 'Dev'].map((env) {
              final on = _targets.contains(env);
              return FilterChip(
                label: Text(env),
                selected: on,
                onSelected: (sel) => setState(() {
                  sel ? _targets.add(env) : _targets.remove(env);
                }),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          GradientButton(
            label: isEdit ? 'Mettre à jour' : 'Enregistrer',
            icon: Icons.check_rounded,
            onPressed: _submit,
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// FEUILLE DE JOURNAUX EN DIRECT (TERMINAL SOMBRE + AUTO-SCROLL)
// ---------------------------------------------------------------------------

class _LogsSheet extends StatefulWidget {
  final Project project;
  final String deploymentId;
  const _LogsSheet({required this.project, required this.deploymentId});

  @override
  State<_LogsSheet> createState() => _LogsSheetState();
}

class _LogsSheetState extends State<_LogsSheet> {
  final _scroll = ScrollController();
  int _lastLen = 0;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _scrollToBottom(int len) {
    if (len == _lastLen) return;
    _lastLen = len;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: D.ui,
          curve: E.out,
        );
      }
    });
  }

  Color _levelColor(LogLevel l) => switch (l) {
        LogLevel.ok => kGreen,
        LogLevel.warn => kAmber,
        LogLevel.error => kRed,
        LogLevel.cmd => kCyan,
        LogLevel.info => const Color(0xFFD4D4D8),
      };

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final h = Hosting.instance;

    return ListenableBuilder(
      listenable: h,
      builder: (context, _) {
        final d = widget.project.deployments
                .where((x) => x.id == widget.deploymentId)
                .firstOrNull ??
            widget.project.deployments.firstOrNull;
        if (d == null) {
          return const SizedBox(
            height: 200,
            child: Center(child: Text('Aucun journal disponible')),
          );
        }
        final building = d.status == DeployStatus.building;
        _scrollToBottom(d.logs.length);

        return SizedBox(
          height: MediaQuery.of(context).size.height * 0.72,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(d.message,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: t.titleMedium),
                          const SizedBox(height: 2),
                          Text(
                            '${d.commit} · ${d.branch} · ${secs(d.duration)}',
                            style: t.labelSmall
                                ?.merge(tabular)
                                .copyWith(color: subtleText(context)),
                          ),
                        ],
                      ),
                    ),
                    StatusPill(status: d.status),
                  ],
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0C0C11),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                          color: Colors.white.withValues(alpha: 0.08)),
                    ),
                    child: ListView.builder(
                      controller: _scroll,
                      itemCount: d.logs.length,
                      itemBuilder: (context, i) {
                        final line = d.logs[i];
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 5),
                          child: Text.rich(
                            TextSpan(children: [
                              TextSpan(
                                text: '${hhmmss(line.at)}  ',
                                style: const TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 11.5,
                                  color: Colors.white38,
                                ),
                              ),
                              TextSpan(
                                text: line.text,
                                style: TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 12,
                                  height: 1.4,
                                  color: _levelColor(line.level),
                                  fontWeight: line.level == LogLevel.cmd
                                      ? FontWeight.w700
                                      : FontWeight.w400,
                                ),
                              ),
                            ]),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    OutlinedButton.icon(
                      onPressed: () {
                        final text = d.logs
                            .map((l) => '[${hhmmss(l.at)}] ${l.text}')
                            .join('\n');
                        copy(context, text, what: 'Journal');
                      },
                      icon: const Icon(Icons.content_copy_rounded, size: 16),
                      label: const Text('Copier'),
                    ),
                    const Spacer(),
                    if (building)
                      FilledButton.tonalIcon(
                        style: FilledButton.styleFrom(
                          foregroundColor: kRed,
                        ),
                        onPressed: () => h.cancel(widget.project, d),
                        icon: const Icon(Icons.stop_rounded, size: 18),
                        label: const Text('Annuler'),
                      )
                    else if (d.status == DeployStatus.ready && !d.current)
                      FilledButton.icon(
                        onPressed: () {
                          h.promote(widget.project, d);
                          Navigator.pop(context);
                          toast(context, 'Déploiement ${d.commit} en prod');
                        },
                        icon: const Icon(Icons.history_rounded, size: 17),
                        label: const Text('Promouvoir'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
