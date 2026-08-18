import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:youggydrome_mobile/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:youggydrome_mobile/shared/api/api_client.dart';
import 'package:youggydrome_mobile/shared/audio/queue_sync_service.dart';
import 'package:youggydrome_mobile/shared/audio/youggy_audio_handler.dart';
import 'package:youggydrome_mobile/shared/data/library_scope.dart';

class MockApiClient extends Mock implements ApiClient {}

class MockLibraryScope extends Mock implements LibraryScope {}

class MockQueueSyncService extends Mock implements QueueSyncService {}

class MockAudioHandler extends Mock implements YouggyAudioHandler {}

void main() {
  late MockApiClient api;
  late MockLibraryScope scope;
  late MockQueueSyncService queueSync;
  late MockAudioHandler handler;
  late StreamController<void> sessionLost;

  AuthBloc buildBloc() => AuthBloc(
        api: api,
        scope: scope,
        queueSync: queueSync,
        handler: handler,
      );

  setUp(() {
    api = MockApiClient();
    scope = MockLibraryScope();
    queueSync = MockQueueSyncService();
    handler = MockAudioHandler();
    sessionLost = StreamController<void>.broadcast();
    when(() => api.onSessionLost).thenAnswer((_) => sessionLost.stream);
    when(() => queueSync.restore()).thenAnswer((_) async => false);
    when(() => handler.clearQueue()).thenAnswer((_) async {});
    when(() => api.logout()).thenAnswer((_) async {});
  });

  tearDown(() async {
    await sessionLost.close();
  });

  blocTest<AuthBloc, AuthState>(
    'une session restaurée authentifie et relance la file sauvegardée',
    build: () {
      when(() => api.restore()).thenAnswer((_) async => true);
      when(() => api.username).thenReturn('hugues');
      return buildBloc();
    },
    act: (AuthBloc bloc) => bloc.add(const AuthStarted()),
    expect: () => <Matcher>[
      isA<AuthState>().having((AuthState s) => s.status, 'statut', AuthStatus.checking),
      isA<AuthState>()
          .having((AuthState s) => s.status, 'statut', AuthStatus.authenticated)
          .having((AuthState s) => s.username, 'utilisateur', 'hugues'),
    ],
    verify: (AuthBloc bloc) {
      verify(() => queueSync.restore()).called(1);
    },
  );

  blocTest<AuthBloc, AuthState>(
    'sans session, on repart sur l’écran de connexion',
    build: () {
      when(() => api.restore()).thenAnswer((_) async => false);
      return buildBloc();
    },
    act: (AuthBloc bloc) => bloc.add(const AuthStarted()),
    skip: 1,
    expect: () => <Matcher>[
      isA<AuthState>()
          .having((AuthState s) => s.status, 'statut', AuthStatus.unauthenticated)
          .having((AuthState s) => s.errorMessage, 'erreur', isNull),
    ],
    verify: (AuthBloc bloc) {
      verifyNever(() => queueSync.restore());
    },
  );

  blocTest<AuthBloc, AuthState>(
    'la connexion nettoie le périmètre de bibliothèque du compte précédent',
    build: () {
      when(() => api.login(
            username: any(named: 'username'),
            password: any(named: 'password'),
            baseUrl: any(named: 'baseUrl'),
          )).thenAnswer((_) async => 'hugues');
      return buildBloc();
    },
    act: (AuthBloc bloc) => bloc.add(const AuthLoginSubmitted(
      username: '  hugues  ',
      password: 'secret',
      baseUrl: ' https://youggydrome.test ',
    )),
    expect: () => <Matcher>[
      // Pendant la soumission on reste « unauthenticated » : le routeur ne doit
      // pas remplacer l'écran de connexion et vider le formulaire.
      isA<AuthState>()
          .having((AuthState s) => s.status, 'statut', AuthStatus.unauthenticated)
          .having((AuthState s) => s.submitting, 'soumission', isTrue),
      isA<AuthState>()
          .having((AuthState s) => s.status, 'statut', AuthStatus.authenticated)
          .having((AuthState s) => s.username, 'utilisateur', 'hugues')
          .having((AuthState s) => s.submitting, 'soumission', isFalse),
    ],
    verify: (AuthBloc bloc) {
      // Les espaces saisis au clavier mobile ne doivent pas partir au serveur.
      verify(() => api.login(
            username: 'hugues',
            password: 'secret',
            baseUrl: 'https://youggydrome.test',
          )).called(1);
      verify(() => scope.reset()).called(1);
    },
  );

  blocTest<AuthBloc, AuthState>(
    'des identifiants refusés affichent le message du serveur',
    build: () {
      when(() => api.login(
            username: any(named: 'username'),
            password: any(named: 'password'),
            baseUrl: any(named: 'baseUrl'),
          )).thenThrow(ApiException('Identifiants invalides.'));
      return buildBloc();
    },
    act: (AuthBloc bloc) => bloc.add(const AuthLoginSubmitted(
      username: 'x',
      password: 'y',
      baseUrl: 'https://youggydrome.test',
    )),
    skip: 1,
    expect: () => <Matcher>[
      isA<AuthState>()
          .having((AuthState s) => s.status, 'statut', AuthStatus.unauthenticated)
          .having((AuthState s) => s.errorMessage, 'erreur', 'Identifiants invalides.')
          .having((AuthState s) => s.submitting, 'soumission', isFalse),
    ],
  );

  blocTest<AuthBloc, AuthState>(
    'la déconnexion arrête la lecture et purge la session',
    build: () {
      when(() => api.restore()).thenAnswer((_) async => true);
      when(() => api.username).thenReturn('hugues');
      return buildBloc();
    },
    act: (AuthBloc bloc) async {
      bloc.add(const AuthStarted());
      await Future<void>.delayed(Duration.zero);
      bloc.add(const AuthLogoutRequested());
    },
    skip: 2,
    expect: () => <Matcher>[
      isA<AuthState>()
          .having((AuthState s) => s.status, 'statut', AuthStatus.unauthenticated)
          .having((AuthState s) => s.username, 'utilisateur', isNull),
    ],
    verify: (AuthBloc bloc) {
      verify(() => handler.clearQueue()).called(1);
      verify(() => api.logout()).called(1);
      verify(() => scope.reset()).called(1);
    },
  );

  blocTest<AuthBloc, AuthState>(
    'une session définitivement perdue ramène au login avec un message',
    build: () {
      when(() => api.restore()).thenAnswer((_) async => true);
      when(() => api.username).thenReturn('hugues');
      return buildBloc();
    },
    act: (AuthBloc bloc) async {
      bloc.add(const AuthStarted());
      await Future<void>.delayed(Duration.zero);
      sessionLost.add(null);
    },
    skip: 2,
    expect: () => <Matcher>[
      isA<AuthState>()
          .having((AuthState s) => s.status, 'statut', AuthStatus.unauthenticated)
          .having((AuthState s) => s.errorMessage, 'erreur', 'Session expirée, reconnecte-toi.'),
    ],
  );

  blocTest<AuthBloc, AuthState>(
    'une perte de session hors connexion est ignorée',
    build: () {
      when(() => api.restore()).thenAnswer((_) async => false);
      return buildBloc();
    },
    act: (AuthBloc bloc) async {
      bloc.add(const AuthStarted());
      await Future<void>.delayed(Duration.zero);
      sessionLost.add(null);
      await Future<void>.delayed(Duration.zero);
    },
    skip: 2,
    expect: () => <Matcher>[],
  );
}
