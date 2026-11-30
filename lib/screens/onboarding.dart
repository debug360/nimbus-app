import 'package:flutter/material.dart';

import '../theme.dart';
import '../widgets.dart';

/// Onboarding : trois écrans, une promesse par écran.
class OnboardingScreen extends StatefulWidget {
  final VoidCallback onDone;
  const OnboardingScreen({super.key, required this.onDone});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  int _page = 0;

  static const _slides = [
    (
      Icons.rocket_launch_rounded,
      'Déployez en 1 geste',
      'Apps Android, sites web, API ou jeux : push Git ou import APK, '
          'CDN mondial 42 PoP et mise en ligne en quelques secondes.',
      [kBrand, kCyan],
    ),
    (
      Icons.terminal_rounded,
      'Journaux, domaines & SSL',
      'Suivez vos builds en direct, revenez en arrière en un clic, '
          'reliez vos domaines personnalisés avec TLS 1.3 et gérez vos secrets.',
      [Color(0xFF8E2DE2), Color(0xFF4A00E0)],
    ),
    (
      Icons.insights_rounded,
      'Trafic & quotas en direct',
      'Explorez vos courbes de requêtes au doigt, surveillez votre stockage '
          'et changez d\'offre sans interruption de service.',
      [Color(0xFF11998E), Color(0xFF38EF7D)],
    ),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _next() {
    if (_page == _slides.length - 1) {
      widget.onDone();
      return;
    }
    _controller.nextPage(duration: D.sheet, curve: E.out);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final last = _page == _slides.length - 1;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            // Passer
            Align(
              alignment: Alignment.centerRight,
              child: Pressable(
                radius: BorderRadius.circular(16),
                onTap: widget.onDone,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    'Passer',
                    style: t.titleSmall?.copyWith(
                      color: subtleText(context),
                    ),
                  ),
                ),
              ),
            ),

            // Slides
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: _slides.length,
                onPageChanged: (i) => setState(() => _page = i),
                itemBuilder: (context, i) {
                  final (icon, title, body, colors) = _slides[i];
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0, end: 1),
                          duration: D.enter,
                          curve: E.out,
                          builder: (context, v, child) => Opacity(
                            opacity: v,
                            child:
                                Transform.scale(scale: 0.94 + 0.06 * v, child: child),
                          ),
                          child: Container(
                            width: 168,
                            height: 168,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(48),
                              gradient: LinearGradient(
                                colors: [colors[0], colors[1]],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: colors[1]
                                      .withValues(alpha: 0.4),
                                  blurRadius: 40,
                                  offset: const Offset(0, 16),
                                ),
                              ],
                            ),
                            child: Icon(icon,
                                color: Colors.white, size: 72),
                          ),
                        ),
                        const SizedBox(height: 40),
                        Text(
                          title,
                          textAlign: TextAlign.center,
                          style: t.headlineSmall,
                        ),
                        const SizedBox(height: 14),
                        Text(
                          body,
                          textAlign: TextAlign.center,
                          style: t.bodyMedium?.copyWith(
                            color: subtleText(context),
                            height: 1.6,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),

            // Contrôles
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
              child: Row(
                children: [
                  Row(
                    children: List.generate(_slides.length, (i) {
                      final active = i == _page;
                      return AnimatedContainer(
                        duration: D.ui,
                        curve: E.out,
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: active ? 22 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: active ? cs.primary : cs.outlineVariant,
                          borderRadius: BorderRadius.circular(99),
                        ),
                      );
                    }),
                  ),
                  const Spacer(),
                  SizedBox(
                    width: 170,
                    child: GradientButton(
                      label: last ? 'Commencer' : 'Suivant',
                      icon: last
                          ? Icons.rocket_launch_rounded
                          : Icons.arrow_forward_rounded,
                      onPressed: _next,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
