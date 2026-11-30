import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data.dart';
import '../theme.dart';
import '../ui.dart';
import '../widgets.dart';

/// Page détail : fiche complète d'une application hébergée dans le catalogue.
class DetailScreen extends StatefulWidget {
  final StoreApp app;
  const DetailScreen({super.key, required this.app});

  @override
  State<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends State<DetailScreen> {
  double _progress = 0;
  bool _installing = false;
  Timer? _installTimer;

  @override
  void dispose() {
    _installTimer?.cancel();
    super.dispose();
  }

  String get _shareUrl => 'https://nimbus.app/apps/${widget.app.id}';

  void _share() {
    copy(context, _shareUrl, what: 'Lien de ${widget.app.name}');
  }

  void _toggleBookmark() {
    HapticFeedback.selectionClick();
    final state = AppState.instance;
    state.toggleBookmark(widget.app.id);
    final saved = state.isBookmarked(widget.app.id);
    toast(
      context,
      saved
          ? '${widget.app.name} ajoutée aux favoris'
          : '${widget.app.name} retirée des favoris',
      icon: saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
    );
  }

  void _toggleInstall() {
    if (_installing) return;
    final state = AppState.instance;
    HapticFeedback.mediumImpact();

    if (state.isInstalled(widget.app.id)) {
      showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text('Désinstaller ${widget.app.name} ?'),
          content: const Text(
            'Vous pourrez la réinstaller à tout moment depuis le catalogue Nimbus.',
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
                state.toggleInstall(widget.app.id);
                toast(context, '${widget.app.name} désinstallée',
                    icon: Icons.delete_outline_rounded);
              },
              child: const Text('Désinstaller'),
            ),
          ],
        ),
      );
      return;
    }

    setState(() {
      _installing = true;
      _progress = 0;
    });

    var step = 0;
    _installTimer?.cancel();
    _installTimer = Timer.periodic(const Duration(milliseconds: 140), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      step++;
      final next = (step / 10).clamp(0.0, 1.0);
      setState(() => _progress = next);
      if (step >= 10) {
        t.cancel();
        _installTimer = null;
        setState(() => _installing = false);
        state.toggleInstall(widget.app.id);
        HapticFeedback.lightImpact();
        toast(context, '${widget.app.name} installée');
      }
    });
  }

  void _openReportDialog() {
    showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Signaler ${widget.app.name}'),
        content: const Text(
          'Votre signalement a été enregistré pour vérification par l\'équipe de modération Nimbus.',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Fermer'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = widget.app;
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;

    return ListenableBuilder(
      listenable: AppState.instance,
      builder: (context, _) {
        final installed = AppState.instance.isInstalled(app.id);
        final bookmarked = AppState.instance.isBookmarked(app.id);

        return Scaffold(
          appBar: AppBar(
            title: Text(app.name, style: t.titleMedium),
            actions: [
              IconButton(
                tooltip: 'Partager',
                onPressed: _share,
                icon: Icon(Icons.ios_share_rounded,
                    size: 20, color: cs.onSurface),
              ),
              PopupMenuButton<String>(
                tooltip: 'Plus d\'options',
                icon: Icon(Icons.more_vert_rounded,
                    size: 20, color: cs.onSurface),
                onSelected: (v) {
                  if (v == 'copy') _share();
                  if (v == 'bookmark') _toggleBookmark();
                  if (v == 'report') _openReportDialog();
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(
                    value: 'copy',
                    child: Text('Copier le lien'),
                  ),
                  PopupMenuItem(
                    value: 'bookmark',
                    child: Text(bookmarked
                        ? 'Retirer des favoris'
                        : 'Ajouter aux favoris'),
                  ),
                  const PopupMenuDivider(),
                  const PopupMenuItem(
                    value: 'report',
                    child: Text('Signaler l\'application'),
                  ),
                ],
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
            children: [
              _header(context, app),
              const SizedBox(height: 18),
              _stats(context, app),
              const SizedBox(height: 18),
              _installBar(context, app, installed: installed, bookmarked: bookmarked),
              const SizedBox(height: 26),
              _titre(context, 'Captures d\'écran'),
              const SizedBox(height: 10),
              _shots(context, app),
              const SizedBox(height: 26),
              _titre(context, 'À propos de cette application'),
              const SizedBox(height: 8),
              Text(app.description, style: t.bodyMedium),
              const SizedBox(height: 14),
              _chips(context, app),
              const SizedBox(height: 26),
              _titre(context, 'Nouveautés · version ${app.version}'),
              const SizedBox(height: 8),
              Text(app.whatsNew, style: t.bodyMedium),
              const SizedBox(height: 26),
              Row(
                children: [
                  Expanded(
                    child: _titre(context, 'Avis des utilisateurs'),
                  ),
                  Text(
                    '${formatCount(app.ratings)} avis',
                    style: t.bodySmall?.merge(tabular),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              _ratingSummary(context, app),
              const SizedBox(height: 8),
              ...app.reviews.map((r) => _review(context, r)),
            ],
          ),
        );
      },
    );
  }

  Widget _titre(BuildContext context, String s) => Text(
        s,
        style: Theme.of(context).textTheme.titleLarge,
      );

  // --- En-tête -------------------------------------------------------------
  Widget _header(BuildContext context, StoreApp app) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppIcon(app: app, size: 78),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(app.name, style: t.headlineSmall),
              const SizedBox(height: 4),
              Text(
                app.developer,
                style: t.bodyMedium?.copyWith(color: cs.primary),
              ),
              const SizedBox(height: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: cs.primaryContainer,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  app.game ? 'Jeu · ${app.category}' : app.category,
                  style: t.labelSmall?.copyWith(color: cs.onPrimaryContainer),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // --- Statistiques --------------------------------------------------------
  Widget _stats(BuildContext context, StoreApp app) {
    final t = Theme.of(context).textTheme;
    final cell = BoxDecoration(
      color: cardColor(context),
      borderRadius: BorderRadius.circular(18),
    );
    Widget cellWidget(String value, String label, {IconData? icon}) =>
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
            decoration: cell,
            child: Column(
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (icon != null) ...[
                      Icon(icon, size: 14, color: const Color(0xFFFBBF24)),
                      const SizedBox(width: 4),
                    ],
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(value,
                            style: t.titleMedium?.merge(tabular)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  label,
                  style: t.labelSmall?.copyWith(color: subtleText(context)),
                ),
              ],
            ),
          ),
        );

    return Row(
      children: [
        cellWidget(app.rating.toStringAsFixed(1), 'note',
            icon: Icons.star_rounded),
        const SizedBox(width: 10),
        cellWidget(formatCount(app.downloads), 'téléch.'),
        const SizedBox(width: 10),
        cellWidget(app.size, 'poids'),
        const SizedBox(width: 10),
        cellWidget('3+', 'âge'),
      ],
    );
  }

  // --- Installation --------------------------------------------------------
  Widget _installBar(
    BuildContext context,
    StoreApp app, {
    required bool installed,
    required bool bookmarked,
  }) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              flex: 3,
              child: GradientButton(
                label: _installing
                    ? '${(_progress * 100).round()} %'
                    : installed
                        ? 'Installée'
                        : 'Installer',
                icon: installed ? Icons.check_rounded : Icons.download_rounded,
                onPressed: _installing ? null : _toggleInstall,
                busy: _installing,
                progress: _progress,
              ),
            ),
            const SizedBox(width: 10),
            Tooltip(
              message: bookmarked ? 'Retirer des favoris' : 'Ajouter aux favoris',
              child: Pressable(
                radius: BorderRadius.circular(16),
                onTap: _toggleBookmark,
                child: Container(
                  height: 52,
                  width: 52,
                  decoration: BoxDecoration(
                    color: bookmarked
                        ? cs.primaryContainer
                        : cardColor(context),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(
                    bookmarked
                        ? Icons.bookmark_rounded
                        : Icons.bookmark_border_rounded,
                    color: bookmarked ? cs.primary : cs.onSurface,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Tooltip(
              message: 'Partager le lien',
              child: Pressable(
                radius: BorderRadius.circular(16),
                onTap: _share,
                child: Container(
                  height: 52,
                  width: 52,
                  decoration: BoxDecoration(
                    color: cardColor(context),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(Icons.share_rounded, color: cs.onSurface),
                ),
              ),
            ),
          ],
        ),
        if (_installing) ...[
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: _progress),
              duration: D.ui,
              curve: E.out,
              builder: (_, v, _) => LinearProgressIndicator(
                value: v,
                minHeight: 4,
                backgroundColor: cs.primaryContainer,
              ),
            ),
          ),
        ],
      ],
    );
  }

  // --- Captures ------------------------------------------------------------
  Widget _shots(BuildContext context, StoreApp app) {
    final t = Theme.of(context).textTheme;
    return SizedBox(
      height: 250,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: app.shots.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, i) {
          final c1 = app.gradient[i % app.gradient.length];
          final c2 = app.gradient[(i + 1) % app.gradient.length];
          return Container(
            width: 132,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: LinearGradient(
                colors: [c1, c2],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
              boxShadow: [
                BoxShadow(
                  color: c2.withValues(alpha: 0.28),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  height: 6,
                  width: 40,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
                const Spacer(),
                Icon(app.icon, color: Colors.white, size: 34),
                const SizedBox(height: 10),
                Text(
                  app.shots[i],
                  style: t.titleSmall?.copyWith(color: Colors.white),
                ),
                const SizedBox(height: 2),
                Text(
                  'Capture ${i + 1}/${app.shots.length}',
                  style: t.labelSmall
                      ?.copyWith(color: Colors.white.withValues(alpha: 0.75)),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // --- Métadonnées ---------------------------------------------------------
  Widget _chips(BuildContext context, StoreApp app) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final items = [
      '${app.version} · ${app.size}',
      'MàJ ${app.updated}',
      'Sans pubs',
      'Chiffré',
    ];
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: items
          .map(
            (e) => Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: cardColor(context),
                borderRadius: BorderRadius.circular(99),
                border: Border.all(
                  color: cs.outlineVariant.withValues(alpha: 0.6),
                ),
              ),
              child: Text(e, style: t.labelSmall),
            ),
          )
          .toList(),
    );
  }

  // --- Avis ----------------------------------------------------------------
  Widget _ratingSummary(BuildContext context, StoreApp app) {
    final t = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardColor(context),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Column(
            children: [
              Text(
                app.rating.toStringAsFixed(1),
                style: t.headlineSmall?.merge(tabular),
              ),
              const SizedBox(height: 2),
              Stars(rating: app.rating, size: 16),
              const SizedBox(height: 4),
              Text(
                formatCount(app.ratings),
                style: t.labelSmall?.copyWith(color: subtleText(context)),
              ),
            ],
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              children: List.generate(5, (i) {
                final star = 5 - i;
                final ratio = [0.72, 0.16, 0.06, 0.03, 0.03][i];
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      Text('$star', style: t.labelSmall?.merge(tabular)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(99),
                          child: TweenAnimationBuilder<double>(
                            tween: Tween(begin: 0, end: ratio),
                            duration: D.enter + Duration(milliseconds: 60 * i),
                            curve: E.out,
                            builder: (_, v, _) => LinearProgressIndicator(
                              value: v,
                              minHeight: 6,
                              backgroundColor: Theme.of(context)
                                  .colorScheme
                                  .surfaceContainerHighest,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }

  Widget _review(BuildContext context, Review r) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardColor(context),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 15,
                backgroundColor: cs.primaryContainer,
                child: Text(
                  r.author[0],
                  style: t.labelMedium?.copyWith(color: cs.onPrimaryContainer),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(r.author, style: t.titleSmall, maxLines: 1),
              ),
              Text(r.date,
                  style: t.labelSmall?.copyWith(color: subtleText(context))),
            ],
          ),
          const SizedBox(height: 8),
          Stars(rating: r.stars.toDouble()),
          const SizedBox(height: 6),
          Text(r.text, style: t.bodyMedium),
        ],
      ),
    );
  }
}
