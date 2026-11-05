# YouggyDrome — application Android

Client Flutter pour le [serveur YouggyDrome](https://github.com/sculpture-binaire/youggydrome),
qui se connecte à une bibliothèque Navidrome. Ce dépôt contient l’application Android ;
le déploiement du serveur et de PostgreSQL est décrit dans le dépôt serveur.

## Prérequis

- Flutter compatible avec Dart 3.8.1 ou plus récent et les contraintes de `pubspec.yaml`.
- Un SDK Android avec API 36, les outils de compilation et le NDK 27.0.12077973.
- Un JDK compatible avec Gradle (JDK 17) et un téléphone Android 7.0/API 24 minimum,
  ou un émulateur. Pour Google Cast, les services Google Play sont nécessaires.
- Un serveur YouggyDrome accessible en HTTPS avec un certificat reconnu, relié à
  Navidrome et PostgreSQL. L’application ne se connecte pas directement à Navidrome.

## Compiler et lancer

```sh
git clone https://github.com/sculpture-binaire/youggydrome-mobile.git
cd youggydrome-mobile
flutter doctor
flutter pub get
flutter devices
flutter run -d <identifiant-appareil>
```

À l’écran de connexion, ouvrir **Changer de serveur** et saisir l’adresse HTTPS de
son propre serveur YouggyDrome, sans suffixe `/api/v1`, puis utiliser ses identifiants
Navidrome. L’adresse `https://youggydrome.example.com` est un exemple à remplacer.
Depuis un téléphone, `localhost` désigne le téléphone. Depuis l’émulateur Android,
`10.0.2.2` permet de joindre l’hôte ; privilégier un nom HTTPS valide pour le serveur.

## Construire un APK ou un App Bundle

```sh
flutter build apk --release
flutter build appbundle --release
```

Les résultats sont `build/app/outputs/flutter-apk/app-release.apk` et
`build/app/outputs/bundle/release/app-release.aab`.
Sans configuration de signature personnelle, la compilation utilise une clé de
développement pour les essais. Pour distribuer une version ou utiliser Google Play,
créer sa propre clé et conserver cette même clé pour les mises à jour :

```sh
keytool -genkeypair -v -keystore android/release.jks -alias release -keyalg RSA -keysize 2048 -validity 10000
```

Créer ensuite `android/key.properties`, ignoré par Git :

```properties
storePassword=VOTRE_MOT_DE_PASSE
keyPassword=VOTRE_MOT_DE_PASSE
keyAlias=release
storeFile=../release.jks
```

Le chemin est relatif à `android/app/`. Ne pas publier la clé ni ses mots de passe.
Une autre clé ne permet pas de mettre à jour une application déjà installée avec une
signature différente. Pour publier un fork distinct sur Google Play, choisir son
propre `applicationId` dans `android/app/build.gradle.kts`.

## Google Cast

Le téléphone et le récepteur doivent permettre la découverte sur le même réseau.
L’adresse HTTPS du serveur doit être accessible au récepteur, qui lit le flux audio
lui-même. Le morceau annoncé par le récepteur met à jour le lecteur, la file d’attente
et la surbrillance dans l’album ou la playlist. Le curseur de volume et les commandes
de volume Android pilotent l’enceinte pendant le cast ; son volume est synchronisé
avec l’interface. À la déconnexion, le volume local est rétabli.

## Tests

```sh
flutter analyze
flutter test
```

La suite couvre les modèles, l’API, l’authentification, les bibliothèques, la lecture
et le cast. `test/features/cast_playlist_sync_test.dart` vérifie notamment le passage
automatique au titre suivant dans les vues album et playlist, le curseur de volume,
les boutons Android et le retour en lecture locale. Une enceinte réelle est nécessaire
pour compléter les vérifications du cast après installation.

## Structure et ressources

- `lib/core/` : thème, injection, routeur et composants partagés.
- `lib/shared/` : API, stockage chiffré, modèles, audio et pont Cast Android.
- `lib/features/` : écrans et états de l’application.
- `android/` : projet Android et intégration native de Google Cast.
- `assets/images/` : ressources graphiques incluses ; aucun dossier externe requis.
- `test/` : tests Dart et Flutter.

Pour remplacer les icônes, modifier `assets/images/icon.png` et
`assets/images/icon_foreground.png`, puis lancer :

```sh
dart run flutter_launcher_icons
dart run flutter_native_splash:create
```

Sous PowerShell, `scripts/make-icons.ps1` lance ces deux commandes depuis la racine
du projet. Les URL de médias contiennent des jetons de session : les conserver hors
des journaux et utiliser des clés de cache dérivées de l’identifiant de pochette.

Le serveur est déployable avec Docker Compose ; voir son
[guide d’installation](https://github.com/sculpture-binaire/youggydrome#installation-avec-docker).
