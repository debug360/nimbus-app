import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data.dart' show formatCount;
import '../hosting.dart';
import '../theme.dart';
import '../ui.dart';
import '../widgets.dart';
import 'project_detail.dart';

/// Liste des projets hébergés : recherche instantanée, filtres par état et type,
/// redéploiement rapide et accès complet à la console de chaque projet.
class ProjectsScreen extends StatefulWidget {
  final VoidCallback onDeploy;
  const ProjectsScreen({super.key, required this.onDeploy});

  @override
  State<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends State<ProjectsScreen> {
  final _search = TextEditingController();
  int _statusTab = 0; // 0 Tous, 1 En ligne, 2 En cours, 3 Échec
  ProjectKind? _kind;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<Project> _filter(List<Project> all) {
    final q = _search.text.trim().toLowerCase();
    return all.where((p) {
      if (_kind != null && p.kind != _kind) return false;
      if (_statusTab == 1 && p.status != DeployStatus.ready) return false;
      if (_statusTab == 2 && p.status != DeployStatus.building) return false;
      if (_statusTab == 3 && p.status != DeployStatus.failed) return false;
      if (q.isEmpty) return true;
      return p.name.toLowerCase().contains(q) ||
          p.url.toLowerCase().contains(q) ||
          p.repo.toLowerCase().contains(q) ||
          p.kind.framework.toLowerCase().contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final h = Hosting.instance;

    return ListenableBuilder(
      listenable: h,
      builder: (context, _) {
        final items = _filter(h.projects);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // --- En-tête ---
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Projets', style: t.headlineSmall),
                        Text(
                          '${h.projects.length} projet${h.projects.length > 1 ? 's' : ''} hébergé${h.projects.length > 1 ? 's' : ''}',
                          style: t.bodySmall
                              ?.copyWith(color: subtleText(context)),
                        ),
                      ],
                    ),
                  ),
                  Pressable(
                    radius: BorderRadius.circular(14),
                    onTap: widget.onDeploy,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: cs.primary,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.add_rounded,
                              size: 18, color: Colors.white),
                          SizedBox(width: 5),
                          Text(
                            'Nouveau',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // --- Recherche ---
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: TextField(
                controller: _search,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Rechercher un projet, domaine, dépôt…',
                  prefixIcon: Icon(Icons.search_rounded,
                      color: subtleText(context), size: 20),
                  suffixIcon: _search.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: () {
                            _search.clear();
                            setState(() {});
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: cardColor(context),
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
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
                ),
              ),
            ),

            // --- Segmented par état ---
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Segmented(
                items: const ['Tous', 'En ligne', 'En cours', 'Échec'],
                index: _statusTab,
                onChanged: (i) => setState(() => _statusTab = i),
              ),
            ),

            // --- Filtre par type ---
            SizedBox(
              height: 46,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                children: [
                  _kindChip(context, null, 'Tous types', Icons.apps_rounded),
                  for (final k in ProjectKind.values)
                    _kindChip(context, k, k.label, k.icon),
                ],
              ),
            ),

            // --- Liste ---
            Expanded(
              child: items.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(28),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(18),
                              decoration: BoxDecoration(
                                color:
                                    cs.primaryContainer.withValues(alpha: 0.5),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(Icons.cloud_off_rounded,
                                  size: 30, color: cs.primary),
                            ),
                            const SizedBox(height: 14),
                            Text('Aucun projet trouvé', style: t.titleMedium),
                            const SizedBox(height: 6),
                            Text(
                              'Modifiez vos filtres ou déployez un nouveau projet en quelques secondes.',
                              textAlign: TextAlign.center,
                              style: t.bodySmall
                                  ?.copyWith(color: subtleText(context)),
                            ),
                            const SizedBox(height: 18),
                            if (h.projects.isNotEmpty &&
                                (_search.text.isNotEmpty ||
                                    _statusTab != 0 ||
                                    _kind != null))
                              OutlinedButton.icon(
                                onPressed: () {
                                  _search.clear();
                                  setState(() {
                                    _statusTab = 0;
                                    _kind = null;
                                  });
                                },
                                icon: const Icon(Icons.filter_alt_off_rounded,
                                    size: 18),
                                label: const Text('Réinitialiser les filtres'),
                              )
                            else
                              SizedBox(
                                width: 210,
                                child: GradientButton(
                                  label: 'Déployer un projet',
                                  icon: Icons.rocket_launch_rounded,
                                  onPressed: widget.onDeploy,
                                ),
                              ),
                          ],
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, i) => StaggerIn(
                        index: i,
                        child: _ProjectCard(project: items[i]),
                      ),
                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _kindChip(
      BuildContext context, ProjectKind? kind, String label, IconData icon) {
    final active = _kind == kind;
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Pressable(
        radius: BorderRadius.circular(99),
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() => _kind = kind);
        },
        child: AnimatedContainer(
          duration: D.ui,
          curve: E.out,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: active ? cs.primary : cardColor(context),
            borderRadius: BorderRadius.circular(99),
            border: Border.all(
              color: active ? cs.primary : hairline(context),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon,
                  size: 14, color: active ? Colors.white : subtleText(context)),
              const SizedBox(width: 6),
              Text(
                label,
                style: t.labelSmall?.copyWith(
                  color: active ? Colors.white : cs.onSurface,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProjectCard extends StatelessWidget {
  final Project project;
  const _ProjectCard({required this.project});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final latest = project.latest;
    final reg = regions.firstWhere((r) => r.$1 == project.region,
        orElse: () => regions.first);

    return Panel(
      padding: const EdgeInsets.all(15),
      onTap: () => openProject(context, project.id),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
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
                      '${project.kind.framework} · ${reg.$3} ${reg.$2} · ${project.repo}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.labelSmall?.copyWith(color: subtleText(context)),
                    ),
                  ],
                ),
              ),
              Sparkline(values: project.traffic, color: project.gradient.first),
            ],
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: hairline(context)),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: () =>
                      copy(context, 'https://${project.url}', what: project.url),
                  child: Row(
                    children: [
                      Icon(Icons.lock_rounded, size: 13, color: kGreen),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          project.url,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.labelMedium?.copyWith(color: cs.primary),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${formatCount(project.requests24h)} req/j',
                style: t.labelSmall
                    ?.merge(tabular)
                    .copyWith(color: subtleText(context)),
              ),
              const SizedBox(width: 10),
              Pressable(
                radius: BorderRadius.circular(99),
                onTap: project.status == DeployStatus.building
                    ? null
                    : () {
                        HapticFeedback.mediumImpact();
                        Hosting.instance.deploy(project);
                        toast(context, 'Déploiement de ${project.name} lancé',
                            icon: Icons.rocket_launch_rounded);
                      },
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: cs.primaryContainer.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.refresh_rounded, size: 14, color: cs.primary),
                      const SizedBox(width: 4),
                      Text(
                        'Déployer',
                        style: t.labelSmall?.copyWith(
                            color: cs.primary, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (latest != null) ...[
            const SizedBox(height: 8),
            Text(
              '${latest.commit} (${latest.branch}) · ${latest.message} · ${ago(latest.at)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: t.labelSmall?.copyWith(color: subtleText(context)),
            ),
          ],
        ],
      ),
    );
  }
}
