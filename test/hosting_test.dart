import 'package:flutter_test/flutter_test.dart';
import 'package:mon_playstore/data.dart';
import 'package:mon_playstore/hosting.dart';
import 'package:mon_playstore/security.dart';
import 'package:mon_playstore/storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    LocalStorage.instance.reset();
    await LocalStorage.instance.init();
    SecurityVault.instance.resetForTesting();
    Hosting.instance.resetDemo();
    AppState.instance.reset();
  });

  group('Formatage & validation', () {
    test('slugify normalise accents et espaces', () {
      expect(slugify('Mon Super Projet Éclair !'), 'mon-super-projet-eclair');
      expect(slugify('   '), 'mon-projet');
      expect(slugify('Café & Crème'), 'cafe-creme');
    });

    test('isValidDomain valide correctement les noms de domaine', () {
      expect(isValidDomain('vitefaire.app'), isTrue);
      expect(isValidDomain('api.sub.nimbus.fr'), isTrue);
      expect(isValidDomain('localhost'), isFalse);
      expect(isValidDomain('bad domain.com'), isFalse);
      expect(isValidDomain(''), isFalse);
    });

    test('formatCount et secs formatent les valeurs en français', () {
      expect(formatCount(950), '950');
      expect(formatCount(1500), '1,5 k');
      expect(formatCount(2400000), '2,4 M');
      expect(secs(const Duration(seconds: 42)), '42 s');
      expect(secs(const Duration(minutes: 2, seconds: 5)), '2 min 05 s');
    });
  });

  group('Hosting — logique métier & persistance', () {
    test('domaines : ajout, doublon bloqué, principal et suppression', () async {
      final h = Hosting.instance;
      final p = h.byId('vitefaire');

      expect(h.addDomain(p, 'staging.vitefaire.app'), isTrue);
      expect(h.addDomain(p, 'STAGING.VITEFAIRE.APP'), isFalse);

      final added =
          p.domains.firstWhere((d) => d.name == 'staging.vitefaire.app');
      expect(added.state, DomainState.pending);

      await h.verifyDomain(p, added);
      expect(added.state, DomainState.active);

      h.setPrimaryDomain(p, added);
      expect(p.url, 'staging.vitefaire.app');

      // Suppression du domaine principal réattribue un domaine actif.
      h.removeDomain(p, added);
      expect(p.domains.any((d) => d.name == 'staging.vitefaire.app'), isFalse);
      expect(p.domains.any((d) => d.primary), isTrue);
    });

    test('variables : ajout, déduplication et édition', () {
      final h = Hosting.instance;
      final p = h.byId('portfolio');
      final before = p.env.length;

      final v1 = EnvVar('SECRET_TOKEN', 'abc', secret: true);
      h.upsertEnv(p, v1);
      expect(p.env.length, before + 1);

      // Même clé remplace au lieu de dupliquer.
      h.upsertEnv(p, EnvVar('SECRET_TOKEN', 'xyz', secret: false));
      expect(p.env.length, before + 1);
      expect(p.env.firstWhere((e) => e.key == 'SECRET_TOKEN').value, 'xyz');

      // Édition via replacing
      final existing = p.env.firstWhere((e) => e.key == 'SECRET_TOKEN');
      h.upsertEnv(p, EnvVar('NEW_TOKEN', '123'), replacing: existing);
      expect(p.env.any((e) => e.key == 'NEW_TOKEN'), isTrue);
      expect(p.env.any((e) => e.key == 'SECRET_TOKEN'), isFalse);
    });

    test('création, renommage, pause et suppression annulent les timers', () {
      final h = Hosting.instance;
      final created = h.create(
        'TestAPI',
        ProjectKind.api,
        region: 'fra1',
        repo: 'sonya/test-api',
        branch: 'develop',
      );
      expect(h.projects.first.id, created.id);
      expect(created.latest?.status, DeployStatus.building);
      expect(created.latest?.branch, 'develop');

      h.renameProject(created, 'TestAPI v2');
      expect(created.name, 'TestAPI v2');

      h.togglePause(created);
      expect(created.paused, isTrue);
      expect(created.status, DeployStatus.canceled);

      h.deleteProject(created);
      expect(h.maybeById(created.id), isNull);
    });

    test('persistance JSON complète survit au rechargement', () async {
      final h = Hosting.instance;
      h.updateProfile(name: 'Alice Cloud', email: 'alice@cloud.fr');
      h.setDefaultRegion('sin1');
      h.choosePlan(1);
      h.setAnnual(true);
      h.setTwoFactor(false);
      final oldToken = h.cliToken;
      h.regenerateToken();
      expect(h.cliToken, isNot(oldToken));

      final p = h.byId('portfolio');
      h.renameProject(p, 'Portfolio 2026');

      // Simule un redémarrage complet de l'app (en mémoire vidée puis load()).
      h.projects.clear();
      h.userName = 'Reset';
      h.planIndex = 0;
      h.load();

      expect(h.userName, 'Alice Cloud');
      expect(h.userEmail, 'alice@cloud.fr');
      expect(h.defaultRegion, 'sin1');
      expect(h.planIndex, 1);
      expect(h.annual, isTrue);
      expect(h.twoFactorEnabled, isFalse);
      expect(h.byId('portfolio').name, 'Portfolio 2026');
    });
  });

  group('AppState — catalogue & persistance', () {
    test('installations, favoris et historique sont persistés', () {
      final s = AppState.instance;
      expect(s.isBookmarked('photomagic'), isFalse);
      s.toggleBookmark('photomagic');
      expect(s.isBookmarked('photomagic'), isTrue);

      s.addSearch('nimbus');
      expect(s.history.first, 'nimbus');

      // Recharge depuis le stockage local.
      s.load();
      expect(s.isBookmarked('photomagic'), isTrue);
      expect(s.history.first, 'nimbus');

      s.clearHistory();
      expect(s.history, isEmpty);
    });
  });
}
