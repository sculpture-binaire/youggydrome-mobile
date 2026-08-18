import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/album/presentation/pages/album_page.dart';
import '../../features/artist/presentation/pages/artist_page.dart';
import '../../features/auth/presentation/bloc/auth_bloc.dart';
import '../../features/auth/presentation/pages/login_page.dart';
import '../../features/auth/presentation/pages/splash_page.dart';
import '../../features/home/presentation/pages/home_page.dart';
import '../../features/library/presentation/pages/library_page.dart';
import '../../features/player/presentation/pages/player_page.dart';
import '../../features/player/presentation/pages/queue_page.dart';
import '../../features/playlist/presentation/pages/playlist_page.dart';
import '../../features/search/presentation/pages/search_page.dart';
import '../../features/settings/presentation/pages/settings_page.dart';
import '../widgets/app_shell.dart';

/// Routeur de l'application : cinq onglets persistants plus les écrans de détail.
///
/// La redirection est pilotée par l'état d'authentification : tant que la session
/// n'est pas tranchée, on reste sur le splash.
GoRouter createRouter(AuthBloc authBloc) {
  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: _BlocRefresh(authBloc.stream),
    redirect: (BuildContext context, GoRouterState state) {
      final AuthStatus status = authBloc.state.status;
      final String location = state.matchedLocation;
      if (status == AuthStatus.unknown || status == AuthStatus.checking) {
        return location == '/splash' ? null : '/splash';
      }
      if (status == AuthStatus.unauthenticated) {
        return location == '/login' ? null : '/login';
      }
      if (location == '/splash' || location == '/login') return '/home';
      return null;
    },
    routes: <RouteBase>[
      GoRoute(path: '/splash', builder: (_, __) => const SplashPage()),
      GoRoute(path: '/login', builder: (_, __) => const LoginPage()),
      GoRoute(
        path: '/player',
        builder: (_, __) => const PlayerPage(),
      ),
      GoRoute(path: '/queue', builder: (_, __) => const QueuePage()),
      GoRoute(
        path: '/album/:id',
        builder: (BuildContext context, GoRouterState state) =>
            AlbumPage(albumId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/artist/:id',
        builder: (BuildContext context, GoRouterState state) =>
            ArtistPage(artistId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/playlist/:id',
        builder: (BuildContext context, GoRouterState state) =>
            PlaylistPage(playlistId: state.pathParameters['id']!),
      ),
      StatefulShellRoute.indexedStack(
        builder: (BuildContext context, GoRouterState state, StatefulNavigationShell shell) =>
            AppShell(navigationShell: shell),
        branches: <StatefulShellBranch>[
          _branch('/home', const HomePage()),
          _branch('/search', const SearchPage()),
          _branch('/library', const LibraryPage()),
          _branch('/now-playing', const PlayerPage()),
          _branch('/settings', const SettingsPage()),
        ],
      ),
    ],
  );
}

StatefulShellBranch _branch(String path, Widget child) {
  return StatefulShellBranch(
    routes: <RouteBase>[
      GoRoute(path: path, builder: (BuildContext context, GoRouterState state) => child),
    ],
  );
}

/// Adaptateur `Stream` → `Listenable` pour rafraîchir le routeur sur changement
/// d'état d'authentification.
class _BlocRefresh extends ChangeNotifier {
  _BlocRefresh(Stream<AuthState> stream) {
    _subscription = stream.listen((AuthState _) => notifyListeners());
  }

  late final StreamSubscription<AuthState> _subscription;

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
