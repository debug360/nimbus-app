import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'security.dart';
import 'storage.dart';

// ---------------------------------------------------------------------------
// HÉBERGEMENT — modèle complet : projets, déploiements, domaines + SSL,
// variables d'environnement, journaux, quotas, offres et préférences.
// ---------------------------------------------------------------------------

enum ProjectKind { android, web, api, game }

extension ProjectKindX on ProjectKind {
  String get label => switch (this) {
        ProjectKind.android => 'App Android',
        ProjectKind.web => 'Site web',
        ProjectKind.api => 'API',
        ProjectKind.game => 'Jeu',
      };
  IconData get icon => switch (this) {
        ProjectKind.android => Icons.android_rounded,
        ProjectKind.web => Icons.language_rounded,
        ProjectKind.api => Icons.api_rounded,
        ProjectKind.game => Icons.sports_esports_rounded,
      };
  String get framework => switch (this) {
        ProjectKind.android => 'Flutter',
        ProjectKind.web => 'Next.js',
        ProjectKind.api => 'Dart Frog',
        ProjectKind.game => 'Godot',
      };
}

enum DeployStatus { ready, building, queued, failed, canceled }

extension DeployStatusX on DeployStatus {
  String get label => switch (this) {
        DeployStatus.ready => 'En ligne',
        DeployStatus.building => 'Construction',
        DeployStatus.queued => 'En file',
        DeployStatus.failed => 'Échec',
        DeployStatus.canceled => 'Annulé',
      };
  Color get color => switch (this) {
        DeployStatus.ready => const Color(0xFF22C55E),
        DeployStatus.building => const Color(0xFFF59E0B),
        DeployStatus.queued => const Color(0xFF94A3B8),
        DeployStatus.failed => const Color(0xFFEF4444),
        DeployStatus.canceled => const Color(0xFF94A3B8),
      };
}

enum LogLevel { info, ok, warn, error, cmd }

class LogLine {
  final DateTime at;
  final LogLevel level;
  final String text;
  const LogLine(this.at, this.level, this.text);

  Map<String, dynamic> toJson() => {
        'at': at.toIso8601String(),
        'level': level.name,
        'text': text,
      };

  factory LogLine.fromJson(Map<String, dynamic> j) => LogLine(
        DateTime.tryParse(j['at'] as String? ?? '') ?? DateTime.now(),
        LogLevel.values.byName(j['level'] as String? ?? 'info'),
        j['text'] as String? ?? '',
      );
}

class Deployment {
  final String id;
  final String commit;
  final String message;
  final String branch;
  final String author;
  final DateTime at;
  DeployStatus status;
  Duration duration;
  bool current;
  final List<LogLine> logs;

  Deployment({
    required this.id,
    required this.commit,
    required this.message,
    required this.at,
    this.branch = 'main',
    this.author = 'sonya',
    this.status = DeployStatus.ready,
    this.duration = const Duration(seconds: 42),
    this.current = false,
    List<LogLine>? logs,
  }) : logs = logs ?? [];

  Map<String, dynamic> toJson() => {
        'id': id,
        'commit': commit,
        'message': message,
        'branch': branch,
        'author': author,
        'at': at.toIso8601String(),
        'status': status.name,
        'durationMs': duration.inMilliseconds,
        'current': current,
        'logs': logs.map((l) => l.toJson()).toList(),
      };

  factory Deployment.fromJson(Map<String, dynamic> j) {
    final rawStatus =
        DeployStatus.values.byName(j['status'] as String? ?? 'ready');
    // Un build interrompu par la fermeture de l'app est marqué annulé au redémarrage.
    final safeStatus =
        rawStatus == DeployStatus.building ? DeployStatus.canceled : rawStatus;
    return Deployment(
      id: j['id'] as String? ?? 'dpl_0000',
      commit: j['commit'] as String? ?? '0000000',
      message: j['message'] as String? ?? 'Déploiement',
      branch: j['branch'] as String? ?? 'main',
      author: j['author'] as String? ?? 'sonya',
      at: DateTime.tryParse(j['at'] as String? ?? '') ?? DateTime.now(),
      status: safeStatus,
      duration: Duration(milliseconds: (j['durationMs'] as num?)?.toInt() ?? 0),
      current: j['current'] as bool? ?? false,
      logs: (j['logs'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(LogLine.fromJson)
          .toList(),
    );
  }
}

enum DomainState { active, pending, error }

class HostedDomain {
  final String name;
  DomainState state;
  bool primary;
  final bool managed; // sous-domaine *.nimbus.app fourni
  HostedDomain(
    this.name, {
    this.state = DomainState.active,
    this.primary = false,
    this.managed = false,
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'state': state.name,
        'primary': primary,
        'managed': managed,
      };

  factory HostedDomain.fromJson(Map<String, dynamic> j) => HostedDomain(
        j['name'] as String? ?? 'app.nimbus.app',
        state: DomainState.values.byName(j['state'] as String? ?? 'active'),
        primary: j['primary'] as bool? ?? false,
        managed: j['managed'] as bool? ?? false,
      );
}

class EnvVar {
  String key;
  String value;
  bool secret;
  final Set<String> targets; // Production / Préproduction / Dev
  EnvVar(this.key, this.value, {this.secret = true, Set<String>? targets})
      : targets = targets ?? {'Production', 'Préproduction'};

  Map<String, dynamic> toJson() => {
        'key': key,
        'value': secret ? SecurityVault.instance.protectSecret(value) : value,
        'secret': secret,
        'targets': targets.toList(),
      };

  factory EnvVar.fromJson(Map<String, dynamic> j) {
    final isSecret = j['secret'] as bool? ?? true;
    final rawVal = j['value'] as String? ?? '';
    return EnvVar(
      j['key'] as String? ?? '',
      isSecret ? SecurityVault.instance.unprotectSecret(rawVal) : rawVal,
      secret: isSecret,
      targets: (j['targets'] as List? ?? const ['Production'])
          .whereType<String>()
          .toSet(),
    );
  }
}

class Project {
  final String id;
  String name;
  final ProjectKind kind;
  final List<Color> gradient;
  final String region;
  final String repo;
  final List<Deployment> deployments;
  final List<HostedDomain> domains;
  final List<EnvVar> env;
  final List<double> traffic; // requêtes / heure, 24 points
  int storageMb;
  int bandwidthGb;
  bool paused;

  Project({
    required this.id,
    required this.name,
    required this.kind,
    required this.gradient,
    required this.region,
    required this.repo,
    required this.deployments,
    required this.domains,
    required this.env,
    required this.traffic,
    this.storageMb = 120,
    this.bandwidthGb = 4,
    this.paused = false,
  });

  Deployment? get live =>
      deployments.where((d) => d.current).firstOrNull ??
      deployments.where((d) => d.status == DeployStatus.ready).firstOrNull;
  Deployment? get latest => deployments.firstOrNull;
  DeployStatus get status =>
      paused ? DeployStatus.canceled : latest?.status ?? DeployStatus.queued;
  String get url =>
      domains.where((d) => d.primary).firstOrNull?.name ??
      domains.firstOrNull?.name ??
      '$id.nimbus.app';
  int get requests24h => traffic.fold(0.0, (a, b) => a + b).round();

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'kind': kind.name,
        'gradient': gradient.map((c) => c.toARGB32()).toList(),
        'region': region,
        'repo': repo,
        'deployments': deployments.map((d) => d.toJson()).toList(),
        'domains': domains.map((d) => d.toJson()).toList(),
        'env': env.map((e) => e.toJson()).toList(),
        'traffic': traffic,
        'storageMb': storageMb,
        'bandwidthGb': bandwidthGb,
        'paused': paused,
      };

  factory Project.fromJson(Map<String, dynamic> j) {
    final rawGrad = (j['gradient'] as List? ?? const [])
        .whereType<num>()
        .map((n) => Color(n.toInt()))
        .toList();
    final rawTraffic = (j['traffic'] as List? ?? const [])
        .whereType<num>()
        .map((n) => n.toDouble())
        .toList();
    return Project(
      id: j['id'] as String? ?? 'project',
      name: j['name'] as String? ?? 'Projet',
      kind: ProjectKind.values.byName(j['kind'] as String? ?? 'android'),
      gradient: rawGrad.length >= 2
          ? rawGrad
          : const [Color(0xFF6C4CF1), Color(0xFF22D3EE)],
      region: j['region'] as String? ?? 'cdg1',
      repo: j['repo'] as String? ?? 'sonya/projet',
      deployments: (j['deployments'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(Deployment.fromJson)
          .toList(),
      domains: (j['domains'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(HostedDomain.fromJson)
          .toList(),
      env: (j['env'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(EnvVar.fromJson)
          .toList(),
      traffic: rawTraffic.length >= 2 ? rawTraffic : List.filled(24, 0),
      storageMb: (j['storageMb'] as num?)?.toInt() ?? 24,
      bandwidthGb: (j['bandwidthGb'] as num?)?.toInt() ?? 0,
      paused: j['paused'] as bool? ?? false,
    );
  }
}

class Plan {
  final String name;
  final int monthly; // €
  final String tagline;
  final List<String> perks;
  final int storageGb;
  final int bandwidthGb;
  final int buildMinutes;
  const Plan(
    this.name,
    this.monthly,
    this.tagline,
    this.perks, {
    required this.storageGb,
    required this.bandwidthGb,
    required this.buildMinutes,
  });
}

const plans = [
  Plan(
    'Hobby',
    0,
    'Pour vos projets perso',
    [
      'Jusqu\'à 5 projets actifs',
      'Sous-domaine nimbus.app + SSL',
      'Déploiement à chaque push',
      'Analytique 24 h',
    ],
    storageGb: 10,
    bandwidthGb: 100,
    buildMinutes: 300,
  ),
  Plan(
    'Pro',
    12,
    'Pour livrer sérieusement',
    [
      'Projets illimités',
      'Domaines personnalisés illimités',
      'Préproduction par branche',
      'Analytique 30 jours + alertes',
      'Journaux conservés 7 jours',
    ],
    storageGb: 100,
    bandwidthGb: 1000,
    buildMinutes: 3000,
  ),
  Plan(
    'Équipe',
    29,
    'Pour collaborer à plusieurs',
    [
      'Tout Pro, plus :',
      '10 membres, rôles et accès',
      'Régions multiples + basculement',
      'Sauvegardes quotidiennes',
      'Support prioritaire 24/7',
    ],
    storageGb: 500,
    bandwidthGb: 5000,
    buildMinutes: 10000,
  ),
];

const regions = [
  ('cdg1', 'Paris', '🇫🇷'),
  ('fra1', 'Francfort', '🇩🇪'),
  ('iad1', 'Washington', '🇺🇸'),
  ('sin1', 'Singapour', '🇸🇬'),
];

enum ActivityKind { deploy, ssl, error, traffic, rollback, domain, project, security }

extension ActivityKindX on ActivityKind {
  IconData get icon => switch (this) {
        ActivityKind.deploy => Icons.rocket_launch_rounded,
        ActivityKind.ssl => Icons.lock_rounded,
        ActivityKind.error => Icons.error_outline_rounded,
        ActivityKind.traffic => Icons.trending_up_rounded,
        ActivityKind.rollback => Icons.history_rounded,
        ActivityKind.domain => Icons.verified_rounded,
        ActivityKind.project => Icons.dns_rounded,
        ActivityKind.security => Icons.shield_rounded,
      };
}

class Activity {
  final ActivityKind kind;
  final Color color;
  final String text;
  final DateTime at;

  const Activity(this.kind, this.color, this.text, this.at);

  IconData get icon => kind.icon;

  Map<String, dynamic> toJson() => {
        'kind': kind.name,
        'color': color.toARGB32(),
        'text': text,
        'at': at.toIso8601String(),
      };

  factory Activity.fromJson(Map<String, dynamic> j) => Activity(
        ActivityKind.values.byName(j['kind'] as String? ?? 'deploy'),
        Color((j['color'] as num?)?.toInt() ?? 0xFF6C4CF1),
        j['text'] as String? ?? '',
        DateTime.tryParse(j['at'] as String? ?? '') ?? DateTime.now(),
      );
}

// ---------------------------------------------------------------------------
// ÉTAT PERSISTÉ
// ---------------------------------------------------------------------------

class Hosting extends ChangeNotifier {
  static final Hosting instance = Hosting._();
  Hosting._() {
    _seed();
  }

  static const _kStorageKey = 'nimbus_hosting_state_v1';

  final _rnd = math.Random(7);
  final List<Project> projects = [];
  final List<Activity> activity = [];
  int planIndex = 0;
  bool annual = false;

  // Préférences & compte développeur
  String userName = 'Sonya Dev';
  String userEmail = 'sonya@nimbus.dev';
  String defaultRegion = 'cdg1';
  bool buildNotifications = true;
  bool trafficAlerts = true;
  bool twoFactorEnabled = true;
  String cliToken = 'nmb_live_7f4c9a1e8b2d03f6a91c';

  final Map<String, Timer> _builds = {};

  Plan get plan => plans[planIndex.clamp(0, plans.length - 1)];

  int get storageUsedMb => projects.fold(0, (a, p) => a + p.storageMb);
  int get bandwidthUsedGb => projects.fold(0, (a, p) => a + p.bandwidthGb);
  int get buildMinutesUsed => 96 + projects.length * 11;
  int get requests24h => projects.fold(0, (a, p) => a + p.requests24h);
  int get building =>
      projects.where((p) => p.status == DeployStatus.building).length;

  List<double> get traffic => List.generate(
        24,
        (i) => projects.fold(
          0.0,
          (a, p) => a + (i < p.traffic.length ? p.traffic[i] : 0),
        ),
      );

  String get userHandle {
    final base = userName.trim().split(' ').first.toLowerCase();
    final clean = base.replaceAll(RegExp(r'[^a-z0-9_-]'), '');
    return clean.isEmpty ? 'sonya' : clean;
  }

  String get maskedToken {
    if (cliToken.length <= 14) return '••••••••••••';
    return '${cliToken.substring(0, 12)}••••••••${cliToken.substring(cliToken.length - 4)}';
  }

  Project? maybeById(String id) =>
      projects.where((p) => p.id == id).firstOrNull;

  Project byId(String id) => projects.firstWhere((p) => p.id == id);

  // -- persistance ----------------------------------------------------------

  /// Charge l'état sauvegardé depuis SharedPreferences (ou conserve le seed).
  void load() {
    final json = LocalStorage.instance.getJson(_kStorageKey);
    if (json == null) return;
    try {
      final rawProjects = json['projects'];
      if (rawProjects is List) {
        projects
          ..clear()
          ..addAll(
            rawProjects
                .whereType<Map<String, dynamic>>()
                .map(Project.fromJson),
          );
      }
      final rawActivity = json['activity'];
      if (rawActivity is List) {
        activity
          ..clear()
          ..addAll(
            rawActivity
                .whereType<Map<String, dynamic>>()
                .map(Activity.fromJson),
          );
      }
      planIndex =
          ((json['planIndex'] as num?)?.toInt() ?? 0).clamp(0, plans.length - 1);
      annual = json['annual'] as bool? ?? false;
      userName = (json['userName'] as String?)?.trim().isNotEmpty == true
          ? json['userName'] as String
          : 'Sonya Dev';
      userEmail = (json['userEmail'] as String?)?.trim().isNotEmpty == true
          ? json['userEmail'] as String
          : 'sonya@nimbus.dev';
      final savedRegion = json['defaultRegion'] as String? ?? 'cdg1';
      defaultRegion = regions.any((r) => r.$1 == savedRegion)
          ? savedRegion
          : 'cdg1';
      buildNotifications = json['buildNotifications'] as bool? ?? true;
      trafficAlerts = json['trafficAlerts'] as bool? ?? true;
      twoFactorEnabled = json['twoFactorEnabled'] as bool? ?? true;
      final savedToken = json['cliToken'] as String?;
      if (savedToken != null && savedToken.isNotEmpty) {
        final decoded = SecurityVault.instance.unprotectSecret(savedToken);
        if (decoded.startsWith('nmb_')) {
          cliToken = decoded;
        }
      }
      notifyListeners();
    } catch (e) {
      debugPrint('Hosting.load fallback to seed: $e');
      resetDemo(persist: false);
    }
  }

  void _save() {
    LocalStorage.instance.setJson(_kStorageKey, {
      'projects': projects.map((p) => p.toJson()).toList(),
      'activity': activity.take(30).map((a) => a.toJson()).toList(),
      'planIndex': planIndex,
      'annual': annual,
      'userName': userName,
      'userEmail': userEmail,
      'defaultRegion': defaultRegion,
      'buildNotifications': buildNotifications,
      'trafficAlerts': trafficAlerts,
      'twoFactorEnabled': twoFactorEnabled,
      'cliToken': SecurityVault.instance.protectSecret(cliToken),
    });
  }

  /// Réinitialise complètement aux données de démonstration.
  void resetDemo({bool persist = true}) {
    for (final t in _builds.values) {
      t.cancel();
    }
    _builds.clear();
    projects.clear();
    activity.clear();
    planIndex = 0;
    annual = false;
    userName = 'Sonya Dev';
    userEmail = 'sonya@nimbus.dev';
    defaultRegion = 'cdg1';
    buildNotifications = true;
    trafficAlerts = true;
    twoFactorEnabled = true;
    cliToken = 'nmb_live_7f4c9a1e8b2d03f6a91c';
    _seed();
    if (persist) {
      LocalStorage.instance.remove(_kStorageKey);
    }
    notifyListeners();
  }

  // -- seed -----------------------------------------------------------------

  List<double> _curve(double base, double amp, {double phase = 0}) {
    return List.generate(24, (i) {
      final day = math.sin((i / 24) * math.pi * 2 - math.pi / 2 + phase);
      return (base + amp * (day + 1) / 2 + _rnd.nextDouble() * base * 0.25)
          .roundToDouble();
    });
  }

  void _seed() {
    final now = DateTime.now();
    Deployment dep(
      String id,
      String c,
      String m,
      int minAgo, {
      required ProjectKind kind,
      required String repo,
      DeployStatus s = DeployStatus.ready,
      bool cur = false,
      int secs = 38,
      String branch = 'main',
    }) =>
        Deployment(
          id: id,
          commit: c,
          message: m,
          at: now.subtract(Duration(minutes: minAgo)),
          status: s,
          current: cur,
          branch: branch,
          duration: Duration(seconds: secs),
          logs: _fakeLogs(
            now.subtract(Duration(minutes: minAgo)),
            kind: kind,
            repo: repo,
            branch: branch,
            failed: s == DeployStatus.failed,
          ),
        );

    projects.addAll([
      Project(
        id: 'vitefaire',
        name: 'ViteFaire',
        kind: ProjectKind.android,
        gradient: const [Color(0xFF6A11CB), Color(0xFF2575FC)],
        region: 'cdg1',
        repo: 'sonya/vitefaire',
        storageMb: 1840,
        bandwidthGb: 38,
        traffic: _curve(380, 900),
        deployments: [
          dep('dpl_8f2a', '8f2a91c', 'feat: mode focus + minuteur', 14,
              kind: ProjectKind.android,
              repo: 'sonya/vitefaire',
              cur: true,
              secs: 51),
          dep('dpl_71bd', '71bd0e4', 'fix: crash au démarrage Android 15',
              60 * 26,
              kind: ProjectKind.android, repo: 'sonya/vitefaire', secs: 47),
          dep('dpl_5c09', '5c0933a', 'chore: dépendances à jour', 60 * 50,
              kind: ProjectKind.android,
              repo: 'sonya/vitefaire',
              s: DeployStatus.failed,
              secs: 22),
          dep('dpl_3e11', '3e11fa2', 'feat: widgets écran d\'accueil', 60 * 74,
              kind: ProjectKind.android, repo: 'sonya/vitefaire', secs: 49),
        ],
        domains: [
          HostedDomain('vitefaire.app', primary: true),
          HostedDomain('www.vitefaire.app'),
          HostedDomain('vitefaire.nimbus.app', managed: true),
        ],
        env: [
          EnvVar('API_URL', 'https://api.vitefaire.app', secret: false),
          EnvVar('SENTRY_DSN', 'https://4f1c@o221.ingest.sentry.io/77'),
          EnvVar('STRIPE_SECRET', 'sk_live_51Nx…Qe3'),
        ],
      ),
      Project(
        id: 'portfolio',
        name: 'MonPortfolio',
        kind: ProjectKind.web,
        gradient: const [Color(0xFF0EA5E9), Color(0xFF22D3EE)],
        region: 'cdg1',
        repo: 'sonya/portfolio',
        storageMb: 86,
        bandwidthGb: 6,
        traffic: _curve(40, 160, phase: 1),
        deployments: [
          dep('dpl_a19c', 'a19c3d0', 'design: nouvelle page projets', 60 * 5,
              kind: ProjectKind.web,
              repo: 'sonya/portfolio',
              cur: true,
              secs: 19),
          dep('dpl_9e72', '9e72b11', 'contenu: articles de novembre', 60 * 30,
              kind: ProjectKind.web, repo: 'sonya/portfolio', secs: 21),
        ],
        domains: [
          HostedDomain('sonya.dev', primary: true),
          HostedDomain('portfolio-sonya.nimbus.app', managed: true),
        ],
        env: [EnvVar('CONTACT_EMAIL', 'hello@sonya.dev', secret: false)],
      ),
      Project(
        id: 'api',
        name: 'ViteFaire API',
        kind: ProjectKind.api,
        gradient: const [Color(0xFF10B981), Color(0xFF14B8A6)],
        region: 'fra1',
        repo: 'sonya/vitefaire-api',
        storageMb: 412,
        bandwidthGb: 12,
        traffic: _curve(620, 1400, phase: 0.3),
        deployments: [
          dep('dpl_c4e0', 'c4e0f19', 'perf: cache Redis sur /tasks', 60 * 3,
              kind: ProjectKind.api,
              repo: 'sonya/vitefaire-api',
              cur: true,
              secs: 64),
          dep('dpl_b2aa', 'b2aa7c3', 'feat: synchronisation hors-ligne',
              60 * 20,
              kind: ProjectKind.api, repo: 'sonya/vitefaire-api', secs: 58),
        ],
        domains: [
          HostedDomain('api.vitefaire.app', primary: true),
          HostedDomain('vitefaire-api.nimbus.app', managed: true),
        ],
        env: [
          EnvVar('DATABASE_URL', 'postgres://nimbus:••••@db.fra1/vf'),
          EnvVar('REDIS_URL', 'redis://cache.fra1:6379'),
          EnvVar('JWT_SECRET', 'b7e1c0d9f3a24e8c'),
          EnvVar('LOG_LEVEL', 'info', secret: false, targets: {'Production'}),
        ],
      ),
      Project(
        id: 'gamejam',
        name: 'GameJam2026',
        kind: ProjectKind.game,
        gradient: const [Color(0xFFF97316), Color(0xFFEC4899)],
        region: 'cdg1',
        repo: 'sonya/gamejam-2026',
        storageMb: 1480,
        bandwidthGb: 2,
        traffic: _curve(4, 30, phase: 2),
        deployments: [
          dep('dpl_e801', 'e801aa4', 'build: export web WASM', 60 * 10,
              kind: ProjectKind.game,
              repo: 'sonya/gamejam-2026',
              branch: 'jam',
              secs: 133,
              s: DeployStatus.failed),
          dep('dpl_d6f3', 'd6f3c25', 'premier build jouable', 60 * 30,
              kind: ProjectKind.game,
              repo: 'sonya/gamejam-2026',
              branch: 'jam',
              secs: 121,
              cur: true),
        ],
        domains: [
          HostedDomain('gamejam2026.nimbus.app', primary: true, managed: true),
        ],
        env: [],
      ),
    ]);

    activity.addAll([
      Activity(ActivityKind.deploy, const Color(0xFF22C55E),
          'ViteFaire déployé en production',
          now.subtract(const Duration(minutes: 14))),
      Activity(ActivityKind.ssl, const Color(0xFF6C4CF1),
          'Certificat SSL renouvelé · sonya.dev',
          now.subtract(const Duration(hours: 2))),
      Activity(ActivityKind.error, const Color(0xFFEF4444),
          'GameJam2026 · build échoué',
          now.subtract(const Duration(hours: 10))),
      Activity(ActivityKind.traffic, const Color(0xFF0EA5E9),
          'Pic de trafic sur ViteFaire API (+38 %)',
          now.subtract(const Duration(hours: 19))),
    ]);
  }

  List<LogLine> _fakeLogs(
    DateTime t, {
    required ProjectKind kind,
    required String repo,
    required String branch,
    bool failed = false,
  }) {
    final steps = _buildScript(
      kind: kind,
      repo: repo,
      branch: branch,
      failed: failed,
    );
    return [
      for (var i = 0; i < steps.length; i++)
        LogLine(t.add(Duration(milliseconds: 900 * i)), steps[i].$1, steps[i].$2),
    ];
  }

  List<(LogLevel, String)> _buildScript({
    required ProjectKind kind,
    required String repo,
    String branch = 'main',
    bool failed = false,
  }) {
    final (installCmd, buildCmd, compileMsg, artifactSize) = switch (kind) {
      ProjectKind.android => (
          r'$ flutter pub get',
          r'$ flutter build appbundle --release',
          'Compilation Dart AOT → bundle Android (arm64-v8a)',
          '18,4 Mo',
        ),
      ProjectKind.web => (
          r'$ pnpm install --frozen-lockfile',
          r'$ pnpm build',
          'Génération statique & bundles Edge (Next.js)',
          '4,2 Mo',
        ),
      ProjectKind.api => (
          r'$ dart pub get',
          r'$ dart_frog build',
          'Compilation du serveur Dart natif (x86_64)',
          '11,6 Mo',
        ),
      ProjectKind.game => (
          r'$ godot --import --headless',
          r'$ godot --headless --export-release "Web"',
          'Exportation des scènes & compilation WebAssembly',
          '32,8 Mo',
        ),
    };

    return [
      (LogLevel.info, 'Clonage de $repo (branche $branch)'),
      (LogLevel.ok, 'Sources récupérées en 1,2 s'),
      (LogLevel.info, 'Restauration du cache de build'),
      (LogLevel.cmd, installCmd),
      (LogLevel.info, 'Résolution des dépendances terminée'),
      (LogLevel.cmd, buildCmd),
      (LogLevel.info, compileMsg),
      if (failed) ...[
        (LogLevel.error, 'Erreur : ressource introuvable assets/levels/7.json'),
        (LogLevel.error, 'Build interrompu (code de sortie 1)'),
      ] else ...[
        (LogLevel.ok, 'Build terminé · $artifactSize'),
        (LogLevel.info, 'Optimisation et compression Brotli'),
        (LogLevel.info, 'Propagation vers le CDN · 42 points de présence'),
        (LogLevel.ok, 'Certificat SSL TLS 1.3 vérifié'),
        (LogLevel.ok, 'Déploiement en ligne ✓'),
      ],
    ];
  }

  // -- actions --------------------------------------------------------------

  static const _messages = [
    'feat: écran de paramètres',
    'fix: alignement de la barre de navigation',
    'perf: compression des assets statiques',
    'chore: mise à jour des dépendances',
    'design: affinage du thème sombre',
  ];

  /// Lance un déploiement simulé : les lignes de journal arrivent en direct.
  Deployment deploy(
    Project p, {
    String? message,
    String? branch,
    bool fail = false,
  }) {
    final hex = List.generate(7, (_) => '0123456789abcdef'[_rnd.nextInt(16)])
        .join();
    final targetBranch = (branch != null && branch.trim().isNotEmpty)
        ? branch.trim()
        : (p.latest?.branch ?? 'main');
    final d = Deployment(
      id: 'dpl_${hex.substring(0, 4)}',
      commit: hex,
      message: message ?? _messages[_rnd.nextInt(_messages.length)],
      branch: targetBranch,
      author: userHandle,
      at: DateTime.now(),
      status: DeployStatus.building,
      duration: Duration.zero,
    );
    p.paused = false;
    p.deployments.insert(0, d);
    notifyListeners();

    final script = _buildScript(
      kind: p.kind,
      repo: p.repo,
      branch: targetBranch,
      failed: fail,
    );
    var i = 0;
    final start = DateTime.now();
    _builds[d.id]?.cancel();
    _builds[d.id] = Timer.periodic(const Duration(milliseconds: 420), (t) {
      if (i < script.length) {
        d.logs.add(LogLine(DateTime.now(), script[i].$1, script[i].$2));
        d.duration = DateTime.now().difference(start);
        i++;
        notifyListeners();
        return;
      }
      t.cancel();
      _builds.remove(d.id);
      d.status = fail ? DeployStatus.failed : DeployStatus.ready;
      if (!fail) {
        for (final o in p.deployments) {
          o.current = false;
        }
        d.current = true;
      }
      _logActivity(
        fail ? ActivityKind.error : ActivityKind.deploy,
        fail ? const Color(0xFFEF4444) : const Color(0xFF22C55E),
        fail ? '${p.name} · build échoué' : '${p.name} déployé en production',
      );
      _save();
      notifyListeners();
    });
    return d;
  }

  void cancel(Project p, Deployment d) {
    _builds.remove(d.id)?.cancel();
    d.status = DeployStatus.canceled;
    d.logs.add(LogLine(DateTime.now(), LogLevel.warn, 'Annulé par $userHandle'));
    _save();
    notifyListeners();
  }

  /// Retour arrière instantané : on repointe le trafic, sans rebuild.
  void promote(Project p, Deployment d) {
    for (final o in p.deployments) {
      o.current = false;
    }
    d.current = true;
    _logActivity(
      ActivityKind.rollback,
      const Color(0xFF6C4CF1),
      '${p.name} · retour à ${d.commit}',
    );
    _save();
    notifyListeners();
  }

  /// Ajoute un domaine personnalisé. Retourne `false` s'il existe déjà.
  bool addDomain(Project p, String name) {
    final normalized = name.trim().toLowerCase();
    if (normalized.isEmpty ||
        p.domains.any((d) => d.name.toLowerCase() == normalized)) {
      return false;
    }
    final dom = HostedDomain(normalized, state: DomainState.pending);
    if (p.domains.isEmpty) {
      p.domains.add(dom);
    } else {
      p.domains.insert(math.max(0, p.domains.length - 1), dom);
    }
    _save();
    notifyListeners();
    return true;
  }

  /// Définit un domaine vérifié comme domaine principal.
  void setPrimaryDomain(Project p, HostedDomain d) {
    if (d.state != DomainState.active) return;
    for (final other in p.domains) {
      other.primary = other == d;
    }
    _logActivity(
      ActivityKind.domain,
      const Color(0xFF6C4CF1),
      '${d.name} défini comme domaine principal',
    );
    _save();
    notifyListeners();
  }

  /// Vérification DNS simulée (réussit après un court délai).
  Future<bool> verifyDomain(Project p, HostedDomain d) async {
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    d.state = DomainState.active;
    _logActivity(
      ActivityKind.domain,
      const Color(0xFF22C55E),
      '${d.name} vérifié · SSL émis',
    );
    _save();
    notifyListeners();
    return true;
  }

  void removeDomain(Project p, HostedDomain d) {
    if (d.managed || p.domains.length <= 1) return;
    final wasPrimary = d.primary;
    p.domains.remove(d);
    if (wasPrimary && p.domains.isNotEmpty) {
      final candidate =
          p.domains.where((x) => x.state == DomainState.active).firstOrNull ??
              p.domains.first;
      candidate.primary = true;
    }
    _save();
    notifyListeners();
  }

  void upsertEnv(Project p, EnvVar v, {EnvVar? replacing}) {
    if (replacing != null) {
      final i = p.env.indexOf(replacing);
      if (i >= 0) {
        p.env[i] = v;
        _save();
        notifyListeners();
        return;
      }
    }
    final existingIdx = p.env.indexWhere((e) => e.key == v.key);
    if (existingIdx >= 0) {
      p.env[existingIdx] = v;
    } else {
      p.env.add(v);
    }
    _save();
    notifyListeners();
  }

  void removeEnv(Project p, EnvVar v) {
    p.env.remove(v);
    _save();
    notifyListeners();
  }

  void renameProject(Project p, String newName) {
    final trimmed = newName.trim();
    if (trimmed.isEmpty || trimmed == p.name) return;
    final old = p.name;
    p.name = trimmed;
    _logActivity(
      ActivityKind.project,
      const Color(0xFF6C4CF1),
      '$old renommé en $trimmed',
    );
    _save();
    notifyListeners();
  }

  void togglePause(Project p) {
    p.paused = !p.paused;
    _logActivity(
      ActivityKind.project,
      p.paused ? const Color(0xFFF59E0B) : const Color(0xFF22C55E),
      p.paused ? '${p.name} mis en pause' : '${p.name} réactivé',
    );
    _save();
    notifyListeners();
  }

  void deleteProject(Project p) {
    for (final d in p.deployments) {
      _builds.remove(d.id)?.cancel();
    }
    projects.remove(p);
    _logActivity(
      ActivityKind.project,
      const Color(0xFFEF4444),
      '${p.name} supprimé',
    );
    _save();
    notifyListeners();
  }

  void choosePlan(int i) {
    final safe = i.clamp(0, plans.length - 1);
    if (planIndex == safe) return;
    planIndex = safe;
    _logActivity(
      ActivityKind.project,
      const Color(0xFF6C4CF1),
      'Offre passée à ${plan.name}',
    );
    _save();
    notifyListeners();
  }

  void setAnnual(bool v) {
    if (annual == v) return;
    annual = v;
    _save();
    notifyListeners();
  }

  void updateProfile({required String name, required String email}) {
    final n = name.trim();
    final e = email.trim();
    if (n.isNotEmpty) userName = n;
    if (e.isNotEmpty) userEmail = e;
    _save();
    notifyListeners();
  }

  void setDefaultRegion(String code) {
    if (!regions.any((r) => r.$1 == code)) return;
    defaultRegion = code;
    _save();
    notifyListeners();
  }

  void setBuildNotifications(bool v) {
    buildNotifications = v;
    _save();
    notifyListeners();
  }

  void setTrafficAlerts(bool v) {
    trafficAlerts = v;
    _save();
    notifyListeners();
  }

  void setTwoFactor(bool v) {
    twoFactorEnabled = v;
    _logActivity(
      ActivityKind.security,
      v ? const Color(0xFF22C55E) : const Color(0xFFF59E0B),
      v ? 'Authentification 2FA activée' : 'Authentification 2FA désactivée',
    );
    _save();
    notifyListeners();
  }

  String regenerateToken() {
    const chars = '0123456789abcdef';
    final random = math.Random.secure();
    final hex = List.generate(20, (_) => chars[random.nextInt(16)]).join();
    cliToken = 'nmb_live_$hex';
    _logActivity(
      ActivityKind.security,
      const Color(0xFF6C4CF1),
      'Jeton CLI Nimbus régénéré',
    );
    _save();
    notifyListeners();
    return cliToken;
  }

  /// Actualise légèrement la dernière heure de trafic (pull-to-refresh).
  Future<void> refreshMetrics() async {
    await Future<void>.delayed(const Duration(milliseconds: 450));
    for (final p in projects) {
      if (p.paused || p.traffic.isEmpty) continue;
      final last = p.traffic.last;
      final delta = ((_rnd.nextDouble() - 0.35) * math.max(12.0, last * 0.08))
          .roundToDouble();
      p.traffic[p.traffic.length - 1] = math.max(0, last + delta);
    }
    _save();
    notifyListeners();
  }

  /// Création depuis l'assistant « Déployer ».
  Project create(
    String name,
    ProjectKind kind, {
    String? region,
    String? repo,
    String branch = 'main',
  }) {
    final slug = slugify(name);
    const palettes = [
      [Color(0xFF6C4CF1), Color(0xFF22D3EE)],
      [Color(0xFFEC4899), Color(0xFF8B5CF6)],
      [Color(0xFF14B8A6), Color(0xFF84CC16)],
      [Color(0xFFF97316), Color(0xFFEC4899)],
    ];
    final uniqueId =
        '$slug-${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}';
    final safeRepo = (repo != null && repo.trim().isNotEmpty)
        ? repo.trim()
        : '$userHandle/$slug';
    final p = Project(
      id: uniqueId,
      name: name.trim(),
      kind: kind,
      gradient: palettes[projects.length % palettes.length],
      region: region ?? defaultRegion,
      repo: safeRepo,
      storageMb: 24,
      bandwidthGb: 0,
      traffic: List.filled(24, 0),
      deployments: [],
      domains: [
        HostedDomain(
          '${slug.isEmpty ? 'app' : slug}.nimbus.app',
          primary: true,
          managed: true,
        ),
      ],
      env: [],
    );
    projects.insert(0, p);
    deploy(p, message: 'Premier déploiement 🚀', branch: branch);
    _save();
    return p;
  }

  void _logActivity(ActivityKind kind, Color color, String text) {
    activity.insert(0, Activity(kind, color, text, DateTime.now()));
    if (activity.length > 30) {
      activity.removeRange(30, activity.length);
    }
  }

  @override
  void dispose() {
    for (final t in _builds.values) {
      t.cancel();
    }
    super.dispose();
  }
}

// ---------------------------------------------------------------------------
// FORMATAGE & VALIDATION
// ---------------------------------------------------------------------------

String slugify(String input) {
  final s = input
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'[àâä]'), 'a')
      .replaceAll(RegExp(r'[éèêë]'), 'e')
      .replaceAll(RegExp(r'[îï]'), 'i')
      .replaceAll(RegExp(r'[ôö]'), 'o')
      .replaceAll(RegExp(r'[ùûü]'), 'u')
      .replaceAll('ç', 'c')
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-|-$'), '');
  return s.isEmpty ? 'mon-projet' : s;
}

bool isValidDomain(String raw) {
  final v = raw.trim().toLowerCase();
  return RegExp(
    r'^(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]{2,24}$',
  ).hasMatch(v);
}

String ago(DateTime t) {
  final d = DateTime.now().difference(t);
  if (d.isNegative || d.inSeconds < 45) return 'à l\'instant';
  if (d.inMinutes < 60) return 'il y a ${d.inMinutes} min';
  if (d.inHours < 24) return 'il y a ${d.inHours} h';
  if (d.inDays < 30) return 'il y a ${d.inDays} j';
  return 'il y a ${d.inDays ~/ 30} mois';
}

String secs(Duration d) {
  if (d.inMinutes >= 1) {
    return '${d.inMinutes} min ${(d.inSeconds % 60).toString().padLeft(2, '0')} s';
  }
  return '${d.inSeconds} s';
}

String hhmmss(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}:${t.second.toString().padLeft(2, '0')}';
