import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data.dart' show formatCount;
import '../hosting.dart';
import '../theme.dart';
import '../ui.dart';
import '../widgets.dart';
import 'project_detail.dart';

/// Console d'accueil Nimbus : état global, trafic 24 h interactif, projets et activité.
class ConsoleScreen extends StatelessWidget {
  final VoidCallback onDeploy;
  final VoidCallback onProjects;
  final VoidCallback onUsage;

  const ConsoleScreen({
    super.key,
    required this.onDeploy,
    required this.onProjects,
    required this.onUsage,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final h = Hosting.instance;

    return ListenableBuilder(
      listenable: h,
      builder: (context, _) {
        final building = h.building;
        final online = h.projects
            .where((p) => !p.paused && p.status == DeployStatus.ready)
            .length;
        final traffic = h.traffic;

        return RefreshIndicator(
          onRefresh: () async {
            HapticFeedback.lightImpact();
            await h.refreshMetrics();
            if (context.mounted) {
              toast(context, 'Métriques actualisées');
            }
          },
          child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            // --- En-tête ---
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    gradient: const LinearGradient(
                      colors: [kBrand, kCyan],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: kBrand.withValues(alpha: 0.28),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: const Icon(Icons.cloud_rounded,
                      color: Colors.white, size: 22),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Nimbus',
                          style: t.titleLarge?.copyWith(fontSize: 19)),
                      Text(
                        'Console d\'hébergement',
                        style: t.labelSmall
                            ?.copyWith(color: subtleText(context)),
                      ),
                    ],
                  ),
                ),
                Pressable(
                  radius: BorderRadius.circular(99),
                  onTap: onUsage,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                    decoration: BoxDecoration(
                      color: cs.primaryContainer.withValues(alpha: 0.75),
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(
                          color: cs.primary.withValues(alpha: 0.18)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.bolt_rounded, size: 14, color: cs.primary),
                        const SizedBox(width: 4),
                        Text(
                          h.plan.name,
                          style: t.labelSmall?.copyWith(
                            color: cs.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Pressable(
                  radius: BorderRadius.circular(14),
                  onTap: onDeploy,
                  child: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: cs.primary,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.add_rounded,
                        color: Colors.white, size: 22),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 18),

            // --- Bannière d'état système ---
            Panel(
              padding: const EdgeInsets.all(14),
              onTap: onProjects,
              child: Row(
                children: [
                  StatusDot(
                    status: building > 0
                        ? DeployStatus.building
                        : DeployStatus.ready,
                    size: 9,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          building > 0
                              ? '$building déploiement${building > 1 ? 's' : ''} en cours'
                              : 'Tous les services opérationnels',
                          style: t.titleSmall,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$online/${h.projects.length} projets en ligne · CDN 42 PoP · SSL actif',
                          style: t.bodySmall
                              ?.copyWith(color: subtleText(context)),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded,
                      size: 20, color: subtleText(context)),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // --- KPIs (chiffres tabulaires) ---
            Row(
              children: [
                _kpi(
                  context,
                  label: 'Requêtes 24 h',
                  value: formatCount(h.requests24h),
                  delta: '+18 %',
                  deltaColor: kGreen,
                  icon: Icons.show_chart_rounded,
                ),
                const SizedBox(width: 10),
                _kpi(
                  context,
                  label: 'Stockage',
                  value:
                      '${(h.storageUsedMb / 1024).toStringAsFixed(1).replaceAll('.', ',')} Go',
                  delta: '/ ${h.plan.storageGb} Go',
                  deltaColor: subtleText(context),
                  icon: Icons.sd_storage_rounded,
                  onTap: onUsage,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                _kpi(
                  context,
                  label: 'Bande passante',
                  value: '${h.bandwidthUsedGb} Go',
                  delta: '/ ${h.plan.bandwidthGb} Go',
                  deltaColor: subtleText(context),
                  icon: Icons.swap_vert_rounded,
                  onTap: onUsage,
                ),
                const SizedBox(width: 10),
                _kpi(
                  context,
                  label: 'Builds',
                  value: '${h.buildMinutesUsed} min',
                  delta: '/ ${h.plan.buildMinutes} min',
                  deltaColor: subtleText(context),
                  icon: Icons.memory_rounded,
                  onTap: onUsage,
                ),
              ],
            ),

            const SizedBox(height: 14),

            // --- Trafic 24h interactif ---
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Trafic global · 24 h', style: t.titleMedium),
                            const SizedBox(height: 2),
                            Text(
                              'Glissez sur la courbe pour lire par heure',
                              style: t.labelSmall
                                  ?.copyWith(color: subtleText(context)),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(
                          color: kGreen.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          '99,98 %',
                          style: t.labelSmall?.merge(tabular).copyWith(
                              color: kGreen, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  AreaChart(
                    values: traffic,
                    color: kBrand,
                    height: 136,
                    label: (i, v) =>
                        '${i.toString().padLeft(2, '0')} h · ${formatCount(v.round())} req/h',
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            // --- Actions rapides ---
            Row(
              children: [
                _quickAction(context, Icons.rocket_launch_rounded, 'Déployer',
                    'Nouveau projet', onDeploy),
                const SizedBox(width: 10),
                _quickAction(context, Icons.dns_rounded, 'Projets',
                    '${h.projects.length} actifs', onProjects),
                const SizedBox(width: 10),
                _quickAction(context, Icons.speed_rounded, 'Quotas',
                    'Offre ${h.plan.name}', onUsage),
              ],
            ),

            // --- Mes projets ---
            Padding(
              padding: const EdgeInsets.only(top: 22, bottom: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text('Projets récents', style: t.titleLarge),
                  ),
                  Pressable(
                    radius: BorderRadius.circular(10),
                    onTap: onProjects,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      child: Text(
                        'Tout voir',
                        style: TextStyle(
                          color: cs.primary,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            if (h.projects.isEmpty)
              Panel(
                padding: const EdgeInsets.all(22),
                child: Column(
                  children: [
                    Icon(Icons.cloud_upload_outlined,
                        size: 30, color: cs.primary),
                    const SizedBox(height: 10),
                    Text('Aucun projet hébergé', style: t.titleSmall),
                    const SizedBox(height: 4),
                    Text(
                      'Déployez votre première app, site web ou API en quelques secondes.',
                      textAlign: TextAlign.center,
                      style: t.bodySmall?.copyWith(color: subtleText(context)),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: 200,
                      child: GradientButton(
                        label: 'Déployer',
                        icon: Icons.rocket_launch_rounded,
                        onPressed: onDeploy,
                      ),
                    ),
                  ],
                ),
              )
            else
              for (var i = 0; i < h.projects.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: StaggerIn(
                    index: i,
                    child: _ProjectSummaryCard(project: h.projects[i]),
                  ),
                ),

            // --- Activité récente ---
            Padding(
              padding: const EdgeInsets.only(top: 16, bottom: 10),
              child: Text('Activité récente', style: t.titleLarge),
            ),
            Panel(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: h.activity.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Center(
                        child: Text(
                          'Aucune activité récente',
                          style:
                              t.bodySmall?.copyWith(color: subtleText(context)),
                        ),
                      ),
                    )
                  : Column(
                      children: [
                        for (var i = 0; i < h.activity.take(5).length; i++) ...[
                          if (i > 0) Divider(height: 1, color: hairline(context)),
                          _activityRow(context, h.activity[i]),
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

  Widget _kpi(
    BuildContext context, {
    required String label,
    required String value,
    required String delta,
    required Color deltaColor,
    required IconData icon,
    VoidCallback? onTap,
  }) {
    final t = Theme.of(context).textTheme;
    return Expanded(
      child: Panel(
        padding: const EdgeInsets.all(14),
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 15, color: subtleText(context)),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.labelSmall?.copyWith(color: subtleText(context)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(value, style: t.titleLarge?.merge(tabular)),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    delta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.labelSmall
                        ?.merge(tabular)
                        .copyWith(color: deltaColor),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _quickAction(BuildContext context, IconData icon, String title,
      String sub, VoidCallback onTap) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return Expanded(
      child: Panel(
        padding: const EdgeInsets.all(12),
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: cs.primaryContainer.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, size: 18, color: cs.primary),
            ),
            const SizedBox(height: 10),
            Text(title, style: t.titleSmall, maxLines: 1),
            Text(
              sub,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: t.labelSmall?.copyWith(color: subtleText(context)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _activityRow(BuildContext context, Activity a) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: a.color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(a.icon, size: 16, color: a.color),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Text(
              a.text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: t.bodyMedium?.copyWith(fontSize: 13.5),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            ago(a.at),
            style: t.labelSmall?.copyWith(color: subtleText(context)),
          ),
        ],
      ),
    );
  }
}

class _ProjectSummaryCard extends StatelessWidget {
  final Project project;
  const _ProjectSummaryCard({required this.project});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final latest = project.latest;

    return Panel(
      padding: const EdgeInsets.all(14),
      onTap: () => openProject(context, project.id),
      child: Row(
        children: [
          ProjectIcon(project: project, size: 46),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        project.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.titleMedium,
                      ),
                    ),
                    const SizedBox(width: 8),
                    StatusPill(
                      status: project.status,
                      label: project.paused ? 'En pause' : null,
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  project.url,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.bodySmall?.copyWith(color: subtleText(context)),
                ),
                if (latest != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    '${latest.commit} · ${latest.message} · ${ago(latest.at)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.labelSmall?.copyWith(color: subtleText(context)),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Sparkline(
                values: project.traffic,
                color: project.gradient.first,
              ),
              const SizedBox(height: 4),
              Text(
                '${formatCount(project.requests24h)}/j',
                style: t.labelSmall
                    ?.merge(tabular)
                    .copyWith(color: subtleText(context)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
