import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data.dart' show formatCount;
import '../hosting.dart';
import '../theme.dart';
import '../ui.dart';
import '../widgets.dart';
import 'project_detail.dart';

/// Quotas, consommation par projet et offres d'hébergement Nimbus.
class UsageScreen extends StatelessWidget {
  const UsageScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final h = Hosting.instance;

    return ListenableBuilder(
      listenable: h,
      builder: (context, _) {
        final plan = h.plan;
        final storageGb = h.storageUsedMb / 1024.0;

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Quotas & Offres', style: t.headlineSmall),
                      Text(
                        'Offre actuelle : ${plan.name}',
                        style: t.bodySmall
                            ?.copyWith(color: subtleText(context)),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: cs.primaryContainer,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    plan.monthly == 0 ? 'Gratuit' : '${plan.monthly} €/mois',
                    style: t.labelMedium
                        ?.merge(tabular)
                        .copyWith(color: cs.primary),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // --- Jauges de quotas ---
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Consommation du mois', style: t.titleMedium),
                  const SizedBox(height: 14),
                  Meter(
                    label: 'Stockage',
                    used: storageGb,
                    total: plan.storageGb.toDouble(),
                    unit: 'Go',
                    icon: Icons.sd_storage_rounded,
                  ),
                  const SizedBox(height: 14),
                  Meter(
                    label: 'Bande passante CDN',
                    used: h.bandwidthUsedGb.toDouble(),
                    total: plan.bandwidthGb.toDouble(),
                    unit: 'Go',
                    icon: Icons.swap_vert_rounded,
                  ),
                  const SizedBox(height: 14),
                  Meter(
                    label: 'Minutes de build',
                    used: h.buildMinutesUsed.toDouble(),
                    total: plan.buildMinutes.toDouble(),
                    unit: 'min',
                    icon: Icons.memory_rounded,
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // --- Répartition par projet ---
            Text('Par projet', style: t.titleLarge),
            const SizedBox(height: 10),
            Panel(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: h.projects.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Center(
                        child: Text(
                          'Aucun projet actif',
                          style:
                              t.bodySmall?.copyWith(color: subtleText(context)),
                        ),
                      ),
                    )
                  : Column(
                      children: [
                        for (var i = 0; i < h.projects.length; i++) ...[
                          if (i > 0) Divider(height: 1, color: hairline(context)),
                          _projectUsageRow(context, h.projects[i]),
                        ],
                      ],
                    ),
            ),

            const SizedBox(height: 22),

            // --- Offres & facturation ---
            Row(
              children: [
                Expanded(child: Text('Offres', style: t.titleLarge)),
                SizedBox(
                  width: 196,
                  child: Segmented(
                    items: const ['Mensuel', 'Annuel -20%'],
                    index: h.annual ? 1 : 0,
                    onChanged: (i) => h.setAnnual(i == 1),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            for (var i = 0; i < plans.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _planCard(context, i, plans[i], h),
              ),
          ],
        );
      },
    );
  }

  Widget _projectUsageRow(BuildContext context, Project p) {
    final t = Theme.of(context).textTheme;
    return Pressable(
      radius: BorderRadius.circular(12),
      onTap: () => openProject(context, p.id),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          children: [
            ProjectIcon(project: p, size: 36),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.name, style: t.titleSmall),
                  Text(
                    '${(p.storageMb / 1024).toStringAsFixed(2).replaceAll('.', ',')} Go · ${p.bandwidthGb} Go trafic',
                    style: t.labelSmall
                        ?.merge(tabular)
                        .copyWith(color: subtleText(context)),
                  ),
                ],
              ),
            ),
            Text(
              '${formatCount(p.requests24h)} req/j',
              style: t.labelMedium
                  ?.merge(tabular)
                  .copyWith(color: Theme.of(context).colorScheme.primary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _planCard(
      BuildContext context, int index, Plan plan, Hosting h) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final active = h.planIndex == index;
    final price = h.annual && plan.monthly > 0
        ? (plan.monthly * 0.8).round()
        : plan.monthly;

    return Panel(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(plan.name, style: t.titleLarge),
                        if (active) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: kGreen.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Text(
                              'Actuel',
                              style: t.labelSmall?.copyWith(
                                color: kGreen,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      h.annual && price > 0
                          ? '${plan.tagline} · facturé ${price * 12} €/an'
                          : plan.tagline,
                      style:
                          t.bodySmall?.copyWith(color: subtleText(context)),
                    ),
                  ],
                ),
              ),
              Text(
                price == 0 ? '0 €' : '$price €',
                style: t.headlineSmall?.merge(tabular),
              ),
              if (price > 0)
                Text(
                  '/m',
                  style: t.labelSmall?.copyWith(color: subtleText(context)),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _quotaChip(context, '${plan.storageGb} Go stockage'),
              _quotaChip(context, '${plan.bandwidthGb} Go bande passante'),
              _quotaChip(context, '${plan.buildMinutes} min build'),
            ],
          ),
          const SizedBox(height: 12),
          for (final perk in plan.perks)
            Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Row(
                children: [
                  const Icon(Icons.check_rounded, size: 15, color: kGreen),
                  const SizedBox(width: 8),
                  Expanded(child: Text(perk, style: t.bodySmall)),
                ],
              ),
            ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: active
                ? OutlinedButton(
                    onPressed: null,
                    child: const Text('Offre active'),
                  )
                : FilledButton(
                    onPressed: () {
                      HapticFeedback.mediumImpact();
                      h.choosePlan(index);
                      toast(context, 'Passage sur l\'offre ${plan.name} activé');
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor:
                          index == 1 ? cs.primary : cs.secondaryContainer,
                      foregroundColor:
                          index == 1 ? Colors.white : cs.onSecondaryContainer,
                    ),
                    child: Text('Passer à ${plan.name}'),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _quotaChip(BuildContext context, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelSmall?.merge(tabular),
      ),
    );
  }
}
