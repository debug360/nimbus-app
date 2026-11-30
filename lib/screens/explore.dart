import 'package:flutter/material.dart';

import '../data.dart';
import '../theme.dart';
import '../widgets.dart';

/// Explorer : recherche en direct, filtres par catégorie, grille de résultats.
class ExploreScreen extends StatefulWidget {
  final ValueNotifier<String> category;
  final VoidCallback onPublish;

  const ExploreScreen({
    super.key,
    required this.category,
    required this.onPublish,
  });

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen>
    with AutomaticKeepAliveClientMixin {
  final _controller = TextEditingController();
  String _query = '';

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  List<StoreApp> _results(String cat) {
    final q = _query.trim().toLowerCase();
    return apps.where((a) {
      final okCat = cat == 'Tout' || a.category == cat;
      final okQ = q.isEmpty ||
          a.name.toLowerCase().contains(q) ||
          a.developer.toLowerCase().contains(q) ||
          a.category.toLowerCase().contains(q) ||
          a.description.toLowerCase().contains(q);
      return okCat && okQ;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;

    return ValueListenableBuilder<String>(
      valueListenable: widget.category,
      builder: (context, cat, _) {
        final results = _results(cat);
        return ListView(
          padding: const EdgeInsets.only(bottom: 28),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Text('Explorer', style: t.headlineSmall),
            ),

            // --- Recherche ---
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: TextField(
                controller: _controller,
                textInputAction: TextInputAction.search,
                onChanged: (v) => setState(() => _query = v),
                onSubmitted: (_) {
                  AppState.instance.addSearch(_query);
                  FocusScope.of(context).unfocus();
                },
                decoration: InputDecoration(
                  hintText: 'Rechercher une app, un jeu…',
                  prefixIcon:
                      const Icon(Icons.search_rounded, size: 22),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: () {
                            _controller.clear();
                            setState(() => _query = '');
                          },
                        ),
                  filled: true,
                  fillColor: cardColor(context),
                  hintStyle: t.bodyMedium
                      ?.copyWith(color: subtleText(context)),
                  contentPadding:
                      const EdgeInsets.symmetric(vertical: 16),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),

            // --- Filtres ---
            SizedBox(
              height: 58,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                itemCount: categories.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, i) {
                  final active = categories[i].name == cat;
                  return Pressable(
                    radius: BorderRadius.circular(99),
                    onTap: () => widget.category.value = categories[i].name,
                    child: AnimatedContainer(
                      duration: D.ui,
                      curve: E.out,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 10),
                      decoration: BoxDecoration(
                        color: active ? cs.primary : cardColor(context),
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(
                          color: active
                              ? cs.primary
                              : cs.outlineVariant.withValues(alpha: 0.6),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(categories[i].icon,
                              size: 15,
                              color:
                                  active ? Colors.white : cs.onSurface),
                          const SizedBox(width: 6),
                          Text(
                            categories[i].name,
                            style: t.labelMedium?.copyWith(
                              color: active ? Colors.white : cs.onSurface,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),

            if (_query.trim().isEmpty && cat == 'Tout') ...[
              // --- Recherches récentes ---
              ListenableBuilder(
                listenable: AppState.instance,
                builder: (context, _) {
                  final history = AppState.instance.history;
                  if (history.isEmpty) return const SizedBox.shrink();
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 20, 8, 0),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text('Recherches récentes',
                                  style: t.titleMedium),
                            ),
                            TextButton(
                              onPressed: AppState.instance.clearHistory,
                              child: const Text('Effacer'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: history.map((h) {
                            return Pressable(
                              radius: BorderRadius.circular(99),
                              onTap: () {
                                _controller.text = h;
                                setState(() => _query = h);
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 9),
                                decoration: BoxDecoration(
                                  color: cardColor(context),
                                  borderRadius: BorderRadius.circular(99),
                                  border: Border.all(
                                    color: cs.outlineVariant
                                        .withValues(alpha: 0.6),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.history_rounded,
                                        size: 15, color: subtleText(context)),
                                    const SizedBox(width: 6),
                                    Text(h, style: t.labelMedium),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                  );
                },
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 24, 16, 4),
                child: Text('Suggestions pour vous', style: t.titleMedium),
              ),
            ] else if (_query.trim().isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
                child: Text(
                  '${results.length} résultat${results.length > 1 ? 's' : ''}',
                  style: t.titleMedium,
                ),
              ),
            ],

            // --- Résultats ---
            if (results.isEmpty)
              _empty(context)
            else
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 0.72,
                  ),
                  itemCount: results.length,
                  itemBuilder: (context, i) =>
                      StaggerIn(index: i, child: _GridCard(app: results[i])),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _empty(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: cs.primaryContainer.withValues(alpha: 0.5),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.search_off_rounded,
                size: 34, color: cs.primary),
          ),
          const SizedBox(height: 16),
          Text('Aucun résultat', style: t.titleMedium),
          const SizedBox(height: 6),
          Text(
            'Essayez un autre mot-clé ou une autre catégorie.',
            textAlign: TextAlign.center,
            style: t.bodySmall?.copyWith(color: subtleText(context)),
          ),
        ],
      ),
    );
  }
}

/// Carte de grille (2 colonnes).
class _GridCard extends StatelessWidget {
  final StoreApp app;
  const _GridCard({required this.app});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Pressable(
      radius: BorderRadius.circular(20),
      onTap: () => openDetail(context, app),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: cardColor(context),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppIcon(app: app, size: 50),
            const Spacer(),
            Text(
              app.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: t.titleMedium,
            ),
            const SizedBox(height: 3),
            Text(
              app.category,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: t.bodySmall?.copyWith(color: subtleText(context)),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.star_rounded,
                    size: 13, color: Color(0xFFFBBF24)),
                const SizedBox(width: 3),
                Text(app.rating.toStringAsFixed(1),
                    style: t.labelSmall?.merge(tabular)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    formatCount(app.downloads),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.labelSmall
                        ?.copyWith(color: subtleText(context)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
