# YouggyDrome Mobile (Flutter / Android)

Client mobile de **YouggyDrome**. Il ne parle qu'à l'API `/api/v1` du BFF .NET 8
(`../backend`), jamais directement à Navidrome : le serveur reste privé et c'est lui
qui proxifie flux audio et pochettes.

- Serveur par défaut : `https://youggydrome.example.com`
- Package Android : `ovh.huguesdehen.youggydrome`
- Flutter 3.32.2 / Dart 3.8.1, `minSdk 24`

## Lancer

```bash
flutter pub get
flutter run -d <appareil>
```

La connexion se fait avec les **identifiants Navidrome**. Le champ « Changer de
serveur » de l'écran de connexion permet de viser une autre installation.

## Architecture

```
lib/
├── core/            # thème, routeur, injection, widgets et utilitaires transverses
├── shared/
│   ├── api/         # ApiClient (+ AuthStore chiffré)
│   ├── audio/       # handler audio_service, scrobble, synchro de file
│   ├── data/        # LibraryScope (isolation musique / livres audio)
│   └── models/      # DTOs Subsonic + helpers de désérialisation tolérants
└── features/        # auth, home, search, library, album, artist, playlist, player, settings
                    #   chaque feature : data/ + presentation/{bloc,pages,widgets}
```

`flutter_bloc` pour l'état, `get_it` pour l'injection, `go_router` pour la navigation
(cinq onglets persistants via `StatefulShellRoute`).

Les DTOs Subsonic tiennent lieu d'entités : le BFF est déjà la couche
d'anti-corruption devant Navidrome, une couche `domain/` supplémentaire n'apporterait
qu'un recopiage.

## Points à connaître avant de modifier

- **Jeton en query pour les médias.** `ApiClient.streamUrl()` et `coverArtUrl()`
  suffixent `?auth=<jwt>` : ExoPlayer et la notification média système ne
  transmettent pas d'en-tête personnalisé. Les appels JSON, eux, utilisent
  `Authorization: Bearer`.
- **Clé de cache des pochettes.** L'URL contient le jeton ; `CoverImage` force donc
  `cacheKey: 'cover-<id>-<taille>'`, sinon tout le cache s'invalide à chaque
  reconnexion.
- **Pas de refresh token côté API.** Les identifiants sont conservés dans le
  stockage chiffré et rejoués une seule fois sur `401` (verrou partagé pour éviter
  N reconnexions concurrentes). Si le rejeu échoue, `ApiClient.onSessionLost` ramène
  l'utilisateur au login.
- **Tolérance Subsonic.** Un tableau peut être absent ou sérialisé comme objet
  unique : toujours passer par `asMapList()` de `shared/models/json_utils.dart`.
  Les titres d'une playlist arrivent dans `entry`, pas `song`.
- **Réordonnancement de playlist.** `updatePlaylist` de Subsonic ne sait pas
  déplacer une entrée : `ApiClient.reorderPlaylist()` vide puis recompose la
  playlist en deux appels distincts (le serveur mélangerait sinon retraits et
  ajouts).
- **Livres audio.** Ils vivent dans une seconde bibliothèque Navidrome ;
  `LibraryScope` résout le `musicFolderId` musical pour les exclure des vues
  musicales. Leur interface dédiée reste à faire.
- **`MainActivity` étend `AudioServiceActivity`** et le manifeste déclare le service
  `mediaPlayback` : ne pas revenir à `FlutterActivity`, la notification média cesserait
  de rouvrir l'application.

## Tests

```bash
flutter analyze
flutter test
```

Couverture : modèles et helpers de désérialisation (fixtures JSON réelles),
`ApiClient` (mock `http.Client` : en-têtes, reconnexion silencieuse, query-string du
scrobble et de la file), `LibraryScope`, et les blocs `AuthBloc`, `HomeCubit`,
`LibraryCubit`, `SearchBloc`, `AlbumCubit`, `PlaylistDetailCubit`, plus
`ScrobbleTracker`.

## Périmètre

**Fait** : connexion, accueil (nouveautés, écoutés récemment, mixes par genre),
recherche filtrée, bibliothèque (albums paginés, index d'artistes, playlists,
favoris), détail album / artiste / playlist, lecteur plein écran et mini-lecteur avec
lecture en arrière-plan, file d'attente réordonnable synchronisée avec le client web,
favoris, scrobble, réglages.

**Pas encore** : podcasts, livres audio, radios internet, écoute hors ligne, paroles,
Chromecast — tous ont déjà leurs endpoints côté BFF, seule l'interface manque.

## Icônes

`assets/images/icon.png` et `icon_foreground.png` sont générés depuis
`../../design/youggydrome-logo.webp` (160 × 160) par
`scripts/make-icons.ps1`, puis appliqués avec `dart run flutter_launcher_icons` et
`dart run flutter_native_splash:create`. Le logo source étant petit, l'agrandissement
est un peu doux : à refaire depuis un original vectoriel si l'on en produit un.

## Signature release

`android/key.properties` (non versionné) :

```properties
storePassword=…
keyPassword=…
keyAlias=upload
storeFile=youggydrome-upload.jks
```

Le keystore vit dans `android/` et sa copie de sauvegarde dans
`C:\ClaudeWork\secrets\keystores\`.
