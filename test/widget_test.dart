import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mon_playstore/data.dart';
import 'package:mon_playstore/hosting.dart';
import 'package:mon_playstore/main.dart';
import 'package:mon_playstore/storage.dart';
import 'package:mon_playstore/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    LocalStorage.instance.reset();
    await LocalStorage.instance.init();
    Hosting.instance.resetDemo();
    AppState.instance.reset();
    themeController.value = ThemeMode.light;
    onboardingSeen.value = false;
  });

  testWidgets('Parcours complet Nimbus : onboarding, console, projet, quotas et profil',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MonPlayStoreApp());

    // 1. Onboarding
    expect(find.text('Déployez en 1 geste'), findsOneWidget);
    await tester.tap(find.text('Passer'));
    await tester.pumpAndSettle();

    // 2. Console
    expect(find.text('Nimbus'), findsOneWidget);
    expect(find.text('Trafic global · 24 h'), findsOneWidget);
    expect(find.text('Projets récents'), findsOneWidget);

    // 3. Détail d'un projet (ViteFaire)
    await tester.tap(find.text('ViteFaire').first);
    await tester.pumpAndSettle();
    expect(find.text('Déploiement en production'), findsOneWidget);

    // Onglet Domaines + validation d'un domaine invalide puis valide
    await tester.tap(find.text('Domaines'));
    await tester.pumpAndSettle();
    expect(find.text('vitefaire.app'), findsOneWidget);

    await tester.tap(find.text('Ajouter un domaine personnalisé'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'invalide');
    await tester.tap(find.text('Ajouter'));
    await tester.pumpAndSettle();
    expect(find.textContaining('domaine valide'), findsOneWidget);

    await tester.enterText(find.byType(TextField).last, 'beta.vitefaire.app');
    await tester.tap(find.text('Ajouter'));
    await tester.pumpAndSettle();
    expect(find.text('beta.vitefaire.app'), findsOneWidget);

    // Onglet Variables
    await tester.tap(find.text('Variables'));
    await tester.pumpAndSettle();
    expect(find.text('API_URL'), findsOneWidget);

    // Retour à la coquille (tooltip localisé en français → on cible BackButton)
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    // 4. Projets : recherche + réinitialisation des filtres
    await tester.tap(find.text('Projets').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'introuvable_xyz');
    await tester.pumpAndSettle();
    expect(find.text('Aucun projet trouvé'), findsOneWidget);
    await tester.tap(find.text('Réinitialiser les filtres'));
    await tester.pumpAndSettle();
    expect(find.text('MonPortfolio'), findsOneWidget);

    // 5. Quotas & Offres : bascule annuel & changement d'offre
    await tester.tap(find.text('Quotas').last);
    await tester.pumpAndSettle();
    expect(find.text('Quotas & Offres'), findsOneWidget);
    await tester.tap(find.text('Annuel -20%'));
    await tester.pumpAndSettle();
    expect(find.text('10 €'), findsOneWidget);

    // 6. Profil : thème sombre + catalogue d'applications
    await tester.tap(find.text('Profil').last);
    await tester.pumpAndSettle();
    expect(find.text('Sonya Dev'), findsOneWidget);

    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    expect(themeController.value, ThemeMode.dark);

    // Ouverture du catalogue et détail d'une app
    await tester.drag(find.byType(ListView).first, const Offset(0, -400));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Catalogue d\'applications'));
    await tester.pumpAndSettle();
    expect(find.text('Catalogue Nimbus'), findsOneWidget);

    await tester.tap(find.text('PhotoMagic').first);
    await tester.pumpAndSettle();
    expect(find.text('Installer'), findsOneWidget);

    // Bouton favori actif
    await tester.tap(find.byIcon(Icons.bookmark_border_rounded));
    await tester.pumpAndSettle();
    expect(AppState.instance.isBookmarked('photomagic'), isTrue);
  });

  testWidgets('Assistant Déployer lance un build puis permet de l\'annuler',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    onboardingSeen.value = true;
    await tester.pumpWidget(const MonPlayStoreApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Déployer').last);
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'MonSitePro');
    await tester.pumpAndSettle();

    await tester.drag(find.byType(ListView).first, const Offset(0, -500));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Déployer maintenant'));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('MonSitePro'), findsOneWidget);
    expect(find.text('Annuler le build'), findsOneWidget);

    await tester.tap(find.text('Annuler le build'));
    await tester.pumpAndSettle();
    expect(Hosting.instance.projects.first.status, DeployStatus.canceled);
  });
}
