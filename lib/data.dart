import 'package:flutter/material.dart';

import 'storage.dart';

// ---------------------------------------------------------------------------
// MODÈLES
// ---------------------------------------------------------------------------

class Review {
  final String author;
  final int stars;
  final String text;
  final String date;
  const Review(this.author, this.stars, this.text, this.date);
}

class StoreApp {
  final String id;
  final String name;
  final String developer;
  final String category;
  final IconData icon;
  final List<Color> gradient;
  final double rating;
  final int ratings;
  final int downloads;
  final String size;
  final String version;
  final String updated;
  final String description;
  final String whatsNew;
  final List<String> shots;
  final List<Review> reviews;
  final bool game;

  const StoreApp({
    required this.id,
    required this.name,
    required this.developer,
    required this.category,
    required this.icon,
    required this.gradient,
    required this.rating,
    required this.ratings,
    required this.downloads,
    required this.size,
    required this.version,
    required this.updated,
    required this.description,
    required this.whatsNew,
    required this.shots,
    required this.reviews,
    this.game = false,
  });
}

class Cat {
  final String name;
  final IconData icon;
  const Cat(this.name, this.icon);
}

// ---------------------------------------------------------------------------
// DONNÉES
// ---------------------------------------------------------------------------

const List<Cat> categories = [
  Cat('Tout', Icons.apps_rounded),
  Cat('Productivité', Icons.bolt_rounded),
  Cat('Photo', Icons.photo_camera_rounded),
  Cat('Musique', Icons.graphic_eq_rounded),
  Cat('Sport', Icons.fitness_center_rounded),
  Cat('Développement', Icons.code_rounded),
  Cat('Cuisine', Icons.restaurant_rounded),
  Cat('Voyage', Icons.flight_takeoff_rounded),
  Cat('Finance', Icons.account_balance_rounded),
  Cat('Jeux', Icons.sports_esports_rounded),
  Cat('Éducation', Icons.school_rounded),
  Cat('Bien-être', Icons.self_improvement_rounded),
];

const List<StoreApp> apps = [
  StoreApp(
    id: 'vitefaire',
    name: 'ViteFaire',
    developer: 'Sonya Labs',
    category: 'Productivité',
    icon: Icons.bolt_rounded,
    gradient: [Color(0xFF6A11CB), Color(0xFF2575FC)],
    rating: 4.7,
    ratings: 12540,
    downloads: 340000,
    size: '24 Mo',
    version: '3.2.1',
    updated: '12 nov. 2026',
    description:
        "Gérez vos tâches en un clin d'œil. Listes partagées, rappels "
        "synchronisés sur tous vos appareils et mode hors-ligne complet. "
        "L'interface reste fluide même avec des milliers de tâches, grâce à "
        "un rendu différé et une recherche instantanée.",
    whatsNew:
        "• Nouveau mode focus avec minuteur Pomodoro\n• Rappels intelligents qui apprennent vos habitudes\n• Correction de bugs sur la synchronisation",
    shots: ['Accueil', 'Tâches', 'Rappels'],
    reviews: [
      Review('Amina K.', 5, 'Simple, rapide, zéro prise en tête.', 'il y a 3 j'),
      Review('Karim B.', 4, 'Le mode focus change la vie.', 'il y a 12 j'),
    ],
  ),
  StoreApp(
    id: 'photomagic',
    name: 'PhotoMagic',
    developer: 'Studio Pixel',
    category: 'Photo',
    icon: Icons.auto_fix_high_rounded,
    gradient: [Color(0xFFFF512F), Color(0xFFDD2476)],
    rating: 4.5,
    ratings: 83210,
    downloads: 2100000,
    size: '86 Mo',
    version: '5.0.2',
    updated: '8 nov. 2026',
    description:
        "Retouche automatique, filtres artistiques et export haute "
        "résolution sans filigrane. Le moteur de retouche s'exécute "
        "entièrement sur votre appareil : vos photos ne quittent jamais "
        "le téléphone.",
    whatsNew:
        "• 12 nouveaux filtres argentiques\n• Export HDR pris en charge\n• Gain de vitesse de 40 % à l'import",
    shots: ['Galerie', 'Filtres', 'Export'],
    reviews: [
      Review('Lucie M.', 5, 'Le meilleur rapport qualité/prix.', 'il y a 1 j'),
      Review('Tom R.', 4, 'Superbe, mais un peu gourmand en batterie.', 'il y a 9 j'),
    ],
  ),
  StoreApp(
    id: 'ecouteplus',
    name: 'Écoute+',
    developer: 'SoundWave',
    category: 'Musique',
    icon: Icons.graphic_eq_rounded,
    gradient: [Color(0xFF11998E), Color(0xFF38EF7D)],
    rating: 4.8,
    ratings: 254100,
    downloads: 9800000,
    size: '52 Mo',
    version: '7.4.0',
    updated: '15 nov. 2026',
    description:
        "Des millions de titres, des playlists illimitées et un mode "
        "découverte qui apprend réellement vos goûts. Écoute hors-ligne, "
        "cast multi-pièces et audio sans perte selon votre connexion.",
    whatsNew:
        "• Paroles synchronisées en direct\n• File d'attente partagée entre appareils\n• Réduction du chargement à 120 ms",
    shots: ['Lecture', 'Playlists', 'Découverte'],
    reviews: [
      Review('Sofia D.', 5, "Les recommandations sont bluffantes.", 'il y a 2 j'),
      Review('Yanis L.', 5, 'Hors-ligne impeccable dans le métro.', 'il y a 6 j'),
    ],
  ),
  StoreApp(
    id: 'fitcoach',
    name: 'FitCoach',
    developer: 'HealthTeam',
    category: 'Sport',
    icon: Icons.fitness_center_rounded,
    gradient: [Color(0xFFF7971E), Color(0xFFFFD200)],
    rating: 4.6,
    ratings: 45230,
    downloads: 780000,
    size: '31 Mo',
    version: '2.8.4',
    updated: '3 nov. 2026',
    description:
        "Programmes d'entraînement personnalisés, suivi des calories et "
        "défis hebdomadaires avec vos amis. Chaque séance s'adapte à votre "
        "niveau grâce à l'historique de vos performances.",
    whatsNew:
        "• Coach vocal pendant les séances\n• Synchronisation avec les montres\n• Nouveaux exercices guidés en vidéo",
    shots: ['Programme', 'Statistiques', 'Défis'],
    reviews: [
      Review('Nadia P.', 5, "Enfin un coach qui s'adapte à moi.", 'il y a 5 j'),
      Review('Hugo T.', 4, 'Très bon, j’aimerais plus d’exercices libres.', 'il y a 20 j'),
    ],
  ),
  StoreApp(
    id: 'codego',
    name: 'CodeGo',
    developer: 'DevFactory',
    category: 'Développement',
    icon: Icons.code_rounded,
    gradient: [Color(0xFF232526), Color(0xFF414345)],
    rating: 4.9,
    ratings: 9870,
    downloads: 120000,
    size: '18 Mo',
    version: '1.9.0',
    updated: '18 nov. 2026',
    description:
        "Apprenez Dart, Python et JavaScript avec des exercices corrigés "
        "et un compilateur intégré. Le terminal s'exécute hors-ligne, vos "
        "projets sont sauvegardés automatiquement.",
    whatsNew:
        "• Exercices Dart 3.7 ajoutés\n• Historique du terminal\n• Mode sombre du compiteur",
    shots: ['Exercices', 'Terminal', 'Progression'],
    reviews: [
      Review('Inès V.', 5, "L'exécution directe sur mobile est magique.", 'il y a 4 j'),
      Review('Marc S.', 5, 'Parfait pour réviser le POO.', 'il y a 11 j'),
    ],
  ),
  StoreApp(
    id: 'miammiam',
    name: 'MiamMiam',
    developer: 'Foodies Inc.',
    category: 'Cuisine',
    icon: Icons.restaurant_rounded,
    gradient: [Color(0xFFEB3349), Color(0xFFF45C43)],
    rating: 4.4,
    ratings: 30112,
    downloads: 560000,
    size: '40 Mo',
    version: '4.1.7',
    updated: '29 oct. 2026',
    description:
        "Plus de 10 000 recettes avec vidéos, liste de courses "
        "automatique et menu de la semaine généré selon vos préférences "
        "et le contenu de votre frigo.",
    whatsNew:
        "• Menu de la semaine personnalisé\n• Listes de courses partageables\n• Mode cuisinier mains libres",
    shots: ['Recettes', 'Menu', 'Courses'],
    reviews: [
      Review('Fatou N.', 5, 'Mes courses sont prêtes en 10 secondes.', 'il y a 7 j'),
      Review('Éric G.', 4, 'Belles vidéos, j’aimerais plus de plats rapides.', 'il y a 15 j'),
    ],
  ),
  StoreApp(
    id: 'voyageo',
    name: 'Voyageo',
    developer: 'TripMaker',
    category: 'Voyage',
    icon: Icons.flight_takeoff_rounded,
    gradient: [Color(0xFF2980B9), Color(0xFF6DD5FA)],
    rating: 4.3,
    ratings: 15640,
    downloads: 430000,
    size: '58 Mo',
    version: '6.0.1',
    updated: '5 nov. 2026',
    description:
        "Vols, hôtels et activités au meilleur prix avec alertes de prix "
        "en temps réel. Vos billets et réservations restent disponibles "
        "hors-ligne, même à l'étranger sans forfait.",
    whatsNew:
        "• Alertes de prix en temps réel\n• Billets hors-ligne\n• Itinéraires partagés en un lien",
    shots: ['Recherche', 'Itinéraire', 'Réservation'],
    reviews: [
      Review('Clara B.', 4, 'Alerte prix vraiment utile.', 'il y a 10 j'),
      Review('Samir H.', 5, 'Zéro stress à l’aéroport.', 'il y a 21 j'),
    ],
  ),
  StoreApp(
    id: 'securibank',
    name: 'SécuriBank',
    developer: 'FinTech Secure',
    category: 'Finance',
    icon: Icons.shield_rounded,
    gradient: [Color(0xFF1F4037), Color(0xFF99F2C8)],
    rating: 4.6,
    ratings: 67230,
    downloads: 1400000,
    size: '29 Mo',
    version: '9.3.0',
    updated: '17 nov. 2026',
    description:
        "Banque mobile chiffrée de bout en bout : virements instantanés, "
        "budgets intelligents, carte virtuelle gratuite et notifications "
        "de dépense en direct.",
    whatsNew:
        "• Catégorisation automatique des dépenses\n• Cartes virtuelles éphémères\n• Authentification biométrique renforcée",
    shots: ['Compte', 'Virement', 'Budget'],
    reviews: [
      Review('Julie F.', 5, 'Virements instantanés, sans frais.', 'il y a 1 j'),
      Review('Paul D.', 4, 'Sécurité au top, interface claire.', 'il y a 8 j'),
    ],
  ),
  StoreApp(
    id: 'pixelrush',
    name: 'PixelRush',
    developer: 'NovaPlay',
    category: 'Jeux',
    icon: Icons.sports_esports_rounded,
    gradient: [Color(0xFF8E2DE2), Color(0xFF4A00E0)],
    rating: 4.7,
    ratings: 120400,
    downloads: 5200000,
    size: '148 Mo',
    version: '2.2.0',
    updated: '19 nov. 2026',
    description:
        "Course arcade en ligne jusqu'à 8 joueurs, circuits générés à "
        "chaque partie et classements hebdomadaires. 60 images/s "
        "garantis même sur les appareils d'entrée de gamme.",
    whatsNew:
        "• 4 nouveaux circuits\n• Mode défi entre amis\n• Rééquilibrage des véhicules",
    shots: ['Menu', 'Course', 'Classement'],
    game: true,
    reviews: [
      Review('Léo M.', 5, 'Addictif, les circuits changent tout.', 'il y a 2 j'),
      Review('Sarah K.', 4, 'Très fluide sur mon vieux téléphone.', 'il y a 14 j'),
    ],
  ),
  StoreApp(
    id: 'studinot',
    name: 'StudiNot',
    developer: 'EduWorks',
    category: 'Éducation',
    icon: Icons.school_rounded,
    gradient: [Color(0xFF396AFC), Color(0xFF2948FF)],
    rating: 4.5,
    ratings: 22110,
    downloads: 310000,
    size: '22 Mo',
    version: '3.6.2',
    updated: '10 nov. 2026',
    description:
        "Prenez des notes structurées, transformez-les en fiches de "
        "révision et répétez-les au bon moment grâce à la répétition "
        "espacée. Export PDF et synchronisation multi-appareils.",
    whatsNew:
        "• Fiches générées depuis un cours audio\n• Révision espacée repensée\n• Export PDF amélioré",
    shots: ['Notes', 'Fiches', 'Révisions'],
    reviews: [
      Review('Maya L.', 5, 'Mes notes sont enfin organisées.', 'il y a 6 j'),
      Review('Adam R.', 4, "La répétition espacée fonctionne vraiment.", 'il y a 18 j'),
    ],
  ),
  StoreApp(
    id: 'meditapulse',
    name: 'MeditaPulse',
    developer: 'Zen Studio',
    category: 'Bien-être',
    icon: Icons.self_improvement_rounded,
    gradient: [Color(0xFF43CBFF), Color(0xFF9708CC)],
    rating: 4.8,
    ratings: 41090,
    downloads: 890000,
    size: '35 Mo',
    version: '5.5.1',
    updated: '14 nov. 2026',
    description:
        "Méditations guidées, respiration contrôlée et sommeil profond. "
        "Des séances de 3 à 30 minutes qui s'adaptent à votre niveau "
        "d'énergie et à l'heure de la journée.",
    whatsNew:
        "• Séances adaptées à votre sommeil\n• Sons d'ambiance personnalisables\n• Rappels doux paramétrables",
    shots: ['Accueil', 'Séance', 'Progrès'],
    reviews: [
      Review('Chloé B.', 5, "Je dors deux fois mieux depuis.", 'il y a 3 j'),
      Review('Ryan P.', 5, 'Voix apaisantes, design superbe.', 'il y a 16 j'),
    ],
  ),
  StoreApp(
    id: 'novachat',
    name: 'NovaChat',
    developer: 'SocialLab',
    category: 'Productivité',
    icon: Icons.forum_rounded,
    gradient: [Color(0xFF0F2027), Color(0xFF2C5364)],
    rating: 4.2,
    ratings: 98700,
    downloads: 4100000,
    size: '47 Mo',
    version: '12.1.3',
    updated: '21 nov. 2026',
    description:
        "Messagerie chiffrée, appels vocaux haute définition et groupes "
        "jusqu'à 2000 membres. Vos conversations sont chiffrées sur "
        "l'appareil, pas même nos serveurs ne peuvent les lire.",
    whatsNew:
        "• Messages vocaux accélérés\n• Édition des messages 15 min\n• Appels en 1080p",
    shots: ['Discussions', 'Appel', 'Groupes'],
    reviews: [
      Review('Nora S.', 4, 'Rapide et discret, j’aime.', 'il y a 4 j'),
      Review('Bilal A.', 4, 'Les vocalos sont nets.', 'il y a 13 j'),
    ],
  ),
];

// ---------------------------------------------------------------------------
// ÉTAT GLOBAL DU CATALOGUE (installations, favoris, historique de recherche)
// ---------------------------------------------------------------------------

class AppState extends ChangeNotifier {
  static final AppState instance = AppState._();
  AppState._();

  static const _kStorageKey = 'nimbus_catalog_state_v1';
  static const _defaultInstalled = {'ecouteplus', 'vitefaire'};
  static const _defaultHistory = ['flutter', 'photo', 'jeux'];

  final Set<String> _installed = Set.of(_defaultInstalled);
  final Set<String> _bookmarks = {'codego'};
  final List<String> _history = List.of(_defaultHistory);

  Set<String> get installed => Set.unmodifiable(_installed);
  Set<String> get bookmarks => Set.unmodifiable(_bookmarks);
  List<String> get history => List.unmodifiable(_history);

  bool isInstalled(String id) => _installed.contains(id);
  bool isBookmarked(String id) => _bookmarks.contains(id);

  /// Charge l'état persisté depuis le stockage local.
  void load() {
    final json = LocalStorage.instance.getJson(_kStorageKey);
    if (json == null) return;
    final inst = json['installed'];
    final favs = json['bookmarks'];
    final hist = json['history'];
    if (inst is List) {
      _installed
        ..clear()
        ..addAll(inst.whereType<String>());
    }
    if (favs is List) {
      _bookmarks
        ..clear()
        ..addAll(favs.whereType<String>());
    }
    if (hist is List) {
      _history
        ..clear()
        ..addAll(hist.whereType<String>());
    }
    notifyListeners();
  }

  void _save() {
    LocalStorage.instance.setJson(_kStorageKey, {
      'installed': _installed.toList(),
      'bookmarks': _bookmarks.toList(),
      'history': _history,
    });
  }

  void toggleInstall(String id) {
    _installed.contains(id) ? _installed.remove(id) : _installed.add(id);
    _save();
    notifyListeners();
  }

  void toggleBookmark(String id) {
    _bookmarks.contains(id) ? _bookmarks.remove(id) : _bookmarks.add(id);
    _save();
    notifyListeners();
  }

  void addSearch(String q) {
    final v = q.trim();
    if (v.isEmpty) return;
    _history.remove(v);
    _history.insert(0, v);
    if (_history.length > 6) _history.removeLast();
    _save();
    notifyListeners();
  }

  void clearHistory() {
    if (_history.isEmpty) return;
    _history.clear();
    _save();
    notifyListeners();
  }

  void reset() {
    _installed
      ..clear()
      ..addAll(_defaultInstalled);
    _bookmarks
      ..clear()
      ..add('codego');
    _history
      ..clear()
      ..addAll(_defaultHistory);
    LocalStorage.instance.remove(_kStorageKey);
    notifyListeners();
  }
}

// ---------------------------------------------------------------------------
// FORMATAGE
// ---------------------------------------------------------------------------

/// 3 400 000 → « 3,4 M »
String formatCount(int n) {
  if (n >= 1000000) {
    final v = n / 1000000;
    return '${v.toStringAsFixed(v < 10 ? 1 : 0).replaceAll('.', ',')} M';
  }
  if (n >= 1000) {
    final v = n / 1000;
    return '${v.toStringAsFixed(v < 10 ? 1 : 0).replaceAll('.', ',')} k';
  }
  return '$n';
}

String formatBytes(int mb) {
  if (mb >= 1024) return '${(mb / 1024).toStringAsFixed(1).replaceAll('.', ',')} Go';
  return '$mb Mo';
}
