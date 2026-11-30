# Nimbus — Console d'hébergement mobile (Flutter)

Application mobile **Nimbus** (Flutter / Dart) prête pour la mise en production :
console complète d'hébergement d'applications (Android, Web, API, Jeux), suivi des
déploiements en direct, gestion des domaines personnalisés + SSL, variables
d'environnement chiffrées, quotas, offres et catalogue d'applications intégré.

## Fonctionnalités

- **Console globale** : état des services en temps réel, KPIs tabulaires, graphique de trafic 24 h interactif au doigt, pull-to-refresh et journal d'activité.
- **Projets** : recherche instantanée, filtres par état (Tous / En ligne / En cours / Échec) et par type (App Android, Site web, API, Jeu), redéploiement rapide.
- **Fiche projet complète** :
  - Aperçu, trafic 24 h, stockage et bande passante.
  - Historique des builds, terminal de logs en direct (auto-scroll, copie, annulation) et retour arrière instantané (promotion en prod).
  - Domaines personnalisés, vérification DNS / CNAME, sélection du domaine principal, SSL TLS 1.3.
  - Variables d'environnement chiffrées : création, modification, masquage/affichage, copie et ciblage (Production / Préproduction / Dev).
  - Renommage, mise en pause et suppression sécurisée.
- **Assistant Déployer** : déploiement depuis dépôt Git (dépôt + branche) ou archive APK/ZIP, choix du type, de la région Edge et suivi du build en direct.
- **Quotas & Offres** : jauges de consommation, répartition par projet, bascule facturation mensuelle / annuelle (-20 %) et changement d'offre.
- **Profil & Catalogue** : profil éditable, jeton CLI masqué/régénérable, thème clair/sombre persistant, sécurité & 2FA, politique de confidentialité, licences open source et catalogue d'applications (recherche, favoris, partage, installation).
- **Persistance locale** : toutes les modifications (projets, domaines, variables, thème, profil, onboarding, favoris) sont persistées localement via `shared_preferences`.

## Architecture

```text
lib/
├── main.dart                  # Initialisation, gestion d'erreurs globale, i18n fr_FR
├── storage.dart               # Persistance locale clé-valeur (SharedPreferences)
├── theme.dart                 # Jetons de design, thèmes clair/sombre persistés
├── hosting.dart               # Modèles métier, sérialisation JSON et logique de build
├── data.dart                  # Modèles et état persisté du catalogue d'applications
├── ui.dart                    # Composants console (Panel, AreaChart, Meter, StatusPill…)
├── widgets.dart               # Composants interactifs (Pressable, GradientButton…)
└── screens/
    ├── onboarding.dart        # Écrans de bienvenue (persistés après 1re visite)
    ├── shell.dart             # Coquille 5 onglets avec badges en direct
    ├── console.dart           # Tableau de bord global
    ├── projects.dart          # Liste filtrable et recherche des projets
    ├── project_detail.dart    # Console détaillée d'un projet + terminal de logs
    ├── deploy.dart            # Assistant de déploiement Git / APK-ZIP
    ├── usage.dart             # Quotas, consommation et offres
    ├── profile.dart           # Profil, sécurité 2FA, préférences et mentions légales
    ├── explore.dart           # Catalogue d'applications hébergées
    └── detail.dart            # Fiche détaillée d'une application du catalogue
```

## Développement & Tests

```bash
flutter pub get
flutter analyze
flutter test
flutter run
```

## Mise en production (Google Play Store / Web / iOS)

### 1. Android — Signature Play Store (AAB)

1. Générez votre clé d'envoi (une seule fois, conservez-la en lieu sûr) :
   ```bash
   keytool -genkey -v -keystore android/upload-keystore.jks \
     -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```
2. Copiez `android/key.properties.example` vers `android/key.properties` et renseignez vos mots de passe et le chemin du keystore (ce fichier est déjà ignoré par `.gitignore`).
3. Compilez l'App Bundle optimisé (R8 + réduction des ressources déjà activés) :
   ```bash
   flutter build appbundle --release
   # Résultat : build/app/outputs/bundle/release/app-release.aab
   ```
   Ou pour générer un APK direct :
   ```bash
   flutter build apk --release
   # Résultat : build/app/outputs/flutter-apk/app-release.apk
   ```
4. Importez `app-release.aab` dans **Google Play Console**.

### 2. Web (PWA)

```bash
flutter build web --release
# Résultat : build/web/ (prêt à héberger sur Firebase Hosting, Vercel, Cloudflare Pages…)
```

### 3. iOS (App Store)

Sur macOS avec Xcode configuré (Bundle ID et certificat Apple Developer) :
```bash
flutter build ipa --release
```
