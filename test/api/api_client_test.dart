import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mocktail/mocktail.dart';
import 'package:youggydrome_mobile/shared/api/api_client.dart';
import 'package:youggydrome_mobile/shared/api/auth_store.dart';
import 'package:youggydrome_mobile/shared/models/subsonic_album.dart';
import 'package:youggydrome_mobile/shared/models/subsonic_playlist.dart';

class MockHttpClient extends Mock implements http.Client {}

class MockSecureStorage extends Mock implements FlutterSecureStorage {}

/// Journalise les requêtes pour vérifier URL, en-têtes et corps envoyés.
class RecordedRequest {
  RecordedRequest(this.method, this.uri, this.headers, this.body);

  final String method;
  final Uri uri;
  final Map<String, String>? headers;
  final Object? body;
}

void main() {
  const String base = 'https://youggydrome.test';
  late MockHttpClient http_;
  late MockSecureStorage storage;
  late AuthStore authStore;
  late ApiClient api;
  late List<RecordedRequest> requests;

  setUpAll(() {
    registerFallbackValue(Uri.parse('https://example.test'));
  });

  setUp(() {
    http_ = MockHttpClient();
    storage = MockSecureStorage();
    requests = <RecordedRequest>[];
    when(() => storage.write(key: any(named: 'key'), value: any(named: 'value')))
        .thenAnswer((_) async {});
    when(() => storage.delete(key: any(named: 'key'))).thenAnswer((_) async {});
    when(() => storage.read(key: any(named: 'key'))).thenAnswer((_) async => null);
    when(() => storage.readAll()).thenAnswer((_) async => <String, String>{});
    authStore = AuthStore(storage: storage);
    api = ApiClient(authStore: authStore, httpClient: http_);
    api.useBaseUrl(base);
  });

  /// Programme la réponse d'un GET et enregistre l'appel.
  void stubGet(String body, {int status = 200}) {
    when(() => http_.get(any(), headers: any(named: 'headers')))
        .thenAnswer((Invocation invocation) async {
      requests.add(RecordedRequest(
        'GET',
        invocation.positionalArguments.first as Uri,
        invocation.namedArguments[const Symbol('headers')] as Map<String, String>?,
        null,
      ));
      return http.Response(body, status, headers: <String, String>{
        'content-type': 'application/json; charset=utf-8',
      });
    });
  }

  void stubPost(List<http.Response> responses) {
    int call = 0;
    when(() => http_.post(any(), headers: any(named: 'headers'), body: any(named: 'body')))
        .thenAnswer((Invocation invocation) async {
      requests.add(RecordedRequest(
        'POST',
        invocation.positionalArguments.first as Uri,
        invocation.namedArguments[const Symbol('headers')] as Map<String, String>?,
        invocation.namedArguments[const Symbol('body')],
      ));
      return responses[call++ % responses.length];
    });
  }

  http.Response loginOk({String token = 'jwt-1'}) {
    return http.Response(
      jsonEncode(<String, dynamic>{
        'token': token,
        'username': 'hugues',
        'expiresInSeconds': 604800,
      }),
      200,
      headers: <String, String>{'content-type': 'application/json'},
    );
  }

  group('login', () {
    test('poste les identifiants et persiste la session', () async {
      stubPost(<http.Response>[loginOk()]);

      final String username =
          await api.login(username: 'hugues', password: 'secret', baseUrl: base);

      expect(username, 'hugues');
      expect(api.token, 'jwt-1');
      expect(requests.single.uri.toString(), '$base/api/v1/auth/login');
      expect(
        jsonDecode(requests.single.body! as String),
        <String, String>{'username': 'hugues', 'password': 'secret'},
      );
      verify(() => storage.write(key: 'yd_token', value: 'jwt-1')).called(1);
      verify(() => storage.write(key: 'yd_password', value: 'secret')).called(1);
    });

    test('un 401 au login remonte le message du serveur, pas « session expirée »',
        () async {
      stubPost(<http.Response>[
        http.Response(jsonEncode(<String, String>{'error': 'Identifiants invalides.'}), 401),
      ]);

      expect(
        () => api.login(username: 'x', password: 'y'),
        throwsA(isA<ApiException>()
            .having((ApiException e) => e.message, 'message', 'Identifiants invalides.')
            .having((ApiException e) => e is UnauthorizedException, 'pas Unauthorized', isFalse)),
      );
    });
  });

  group('transport', () {
    test('envoie le jeton en en-tête Authorization', () async {
      stubPost(<http.Response>[loginOk()]);
      await api.login(username: 'hugues', password: 'secret');
      stubGet('{"album":[{"id":"al-1","name":"Wax"}]}');

      final List<SubsonicAlbum> albums = await api.albums(type: 'newest', size: 5);

      expect(albums.single.name, 'Wax');
      final RecordedRequest request = requests.last;
      expect(request.headers?['Authorization'], 'Bearer jwt-1');
      expect(request.uri.queryParameters['type'], 'newest');
      expect(request.uri.queryParameters['size'], '5');
      // Les paramètres nuls ne doivent pas être envoyés.
      expect(request.uri.queryParameters.containsKey('genre'), isFalse);
    });

    test('traduit un corps d’erreur en ApiException', () async {
      stubGet(jsonEncode(<String, String>{'error': 'Album introuvable.'}), status: 404);

      expect(
        () => api.album('inconnu'),
        throwsA(isA<ApiException>()
            .having((ApiException e) => e.message, 'message', 'Album introuvable.')
            .having((ApiException e) => e.statusCode, 'statut', 404)),
      );
    });

    test('scrobble et favoris passent par la query string, sans corps', () async {
      stubPost(<http.Response>[loginOk()]);
      await api.login(username: 'hugues', password: 'secret');
      stubPost(<http.Response>[http.Response('{"ok":true}', 200)]);

      await api.scrobble('s-1', submission: true);
      await api.setStarred(starred: true, albumId: 'al-1');

      final RecordedRequest scrobble = requests[1];
      expect(scrobble.uri.path, '/api/v1/scrobble');
      expect(scrobble.uri.queryParameters, <String, String>{'id': 's-1', 'submission': 'true'});
      expect(scrobble.body, isNull);

      final RecordedRequest star = requests[2];
      expect(star.uri.path, '/api/v1/star');
      expect(star.uri.queryParameters, <String, String>{'albumId': 'al-1'});
    });
  });

  group('pannes réseau', () {
    test('une requête sans réponse est abandonnée avec un message clair', () async {
      when(() => http_.get(any(), headers: any(named: 'headers'))).thenAnswer(
        (_) => Future<http.Response>.delayed(
          ApiClient.requestTimeout + const Duration(seconds: 5),
          () => http.Response('{}', 200),
        ),
      );

      await expectLater(
        api.genres(),
        throwsA(isA<ApiException>()
            .having((ApiException e) => e.message, 'message', 'Le serveur ne répond pas.')),
      );
    }, timeout: Timeout(ApiClient.requestTimeout + const Duration(seconds: 20)));

    test('un serveur injoignable est signalé, pas propagé brut', () async {
      when(() => http_.get(any(), headers: any(named: 'headers')))
          .thenThrow(const SocketException('échec', osError: OSError('Network unreachable', 101)));

      await expectLater(
        api.genres(),
        throwsA(isA<ApiException>().having(
          (ApiException e) => e.message,
          'message',
          'Serveur injoignable (Network unreachable).',
        )),
      );
    });

    test('un échec du client HTTP est traduit', () async {
      when(() => http_.post(any(), headers: any(named: 'headers'), body: any(named: 'body')))
          .thenThrow(http.ClientException('connexion fermée'));

      await expectLater(
        api.login(username: 'hugues', password: 'secret'),
        throwsA(isA<ApiException>().having(
          (ApiException e) => e.message,
          'message',
          'Échec de la requête : connexion fermée',
        )),
      );
    });
  });

  group('reconnexion silencieuse', () {
    test('un 401 déclenche un re-login puis rejoue la requête', () async {
      stubPost(<http.Response>[loginOk(), loginOk(token: 'jwt-2')]);
      await api.login(username: 'hugues', password: 'secret');

      int getCall = 0;
      when(() => http_.get(any(), headers: any(named: 'headers')))
          .thenAnswer((Invocation invocation) async {
        requests.add(RecordedRequest(
          'GET',
          invocation.positionalArguments.first as Uri,
          invocation.namedArguments[const Symbol('headers')] as Map<String, String>?,
          null,
        ));
        getCall++;
        if (getCall == 1) return http.Response('{"error":"Session invalide"}', 401);
        return http.Response('{"playlist":[{"id":"pl-1","name":"Workout"}]}', 200);
      });

      final List<SubsonicPlaylist> playlists = await api.playlists();

      expect(playlists.single.name, 'Workout');
      expect(getCall, 2);
      expect(api.token, 'jwt-2');
      // La requête rejouée porte le nouveau jeton.
      expect(requests.last.headers?['Authorization'], 'Bearer jwt-2');
    });

    test('sans mot de passe stocké, la session est perdue', () async {
      stubGet('{"error":"Session invalide"}', status: 401);
      final Future<void> lost = api.onSessionLost.first;

      await expectLater(api.playlists(), throwsA(isA<UnauthorizedException>()));
      await expectLater(lost, completes);
    });

    test('des appels concurrents ne déclenchent qu’un seul re-login', () async {
      stubPost(<http.Response>[loginOk(), loginOk(token: 'jwt-2')]);
      await api.login(username: 'hugues', password: 'secret');
      final int requestsAfterLogin = requests.length;

      // Le jeton périmé est rejeté ; le nouveau est accepté. Les deux appels
      // concurrents doivent donc partager la même tentative de reconnexion.
      when(() => http_.get(any(), headers: any(named: 'headers')))
          .thenAnswer((Invocation invocation) async {
        if (api.token == 'jwt-1') return http.Response('{"error":"Session invalide"}', 401);
        return http.Response('{}', 200);
      });

      await Future.wait<void>(<Future<void>>[api.playlists(), api.genres()]);

      final int loginCalls = requests
          .skip(requestsAfterLogin)
          .where((RecordedRequest r) => r.uri.path == '/api/v1/auth/login')
          .length;
      expect(loginCalls, 1);
      expect(api.token, 'jwt-2');
    });
  });

  group('URL de média', () {
    test('le flux et la pochette portent le jeton en query', () async {
      stubPost(<http.Response>[loginOk()]);
      await api.login(username: 'hugues', password: 'secret');

      expect(api.streamUrl('s-1'), '$base/api/v1/stream/s-1?auth=jwt-1');
      final Uri cover = Uri.parse(api.coverArtUrl('al-1', size: 600));
      expect(cover.path, '/api/v1/coverart/al-1');
      expect(cover.queryParameters, <String, String>{'size': '600', 'auth': 'jwt-1'});
    });
  });

  group('file d’attente', () {
    test('PUT /queue envoie ids, current et positionMs dans le corps', () async {
      when(() => http_.put(any(), headers: any(named: 'headers'), body: any(named: 'body')))
          .thenAnswer((Invocation invocation) async {
        requests.add(RecordedRequest(
          'PUT',
          invocation.positionalArguments.first as Uri,
          invocation.namedArguments[const Symbol('headers')] as Map<String, String>?,
          invocation.namedArguments[const Symbol('body')],
        ));
        return http.Response('{"ok":true}', 200);
      });

      await api.saveQueue(ids: <String>['s-1', 's-2'], current: 's-2', positionMs: 4200);

      expect(jsonDecode(requests.single.body! as String), <String, dynamic>{
        'ids': <String>['s-1', 's-2'],
        'current': 's-2',
        'positionMs': 4200,
      });
    });
  });

  group('réordonnancement de playlist', () {
    test('vide puis recompose la playlist en deux appels PATCH', () async {
      final List<Object?> bodies = <Object?>[];
      when(() => http_.patch(any(), headers: any(named: 'headers'), body: any(named: 'body')))
          .thenAnswer((Invocation invocation) async {
        bodies.add(invocation.namedArguments[const Symbol('body')]);
        return http.Response('{"ok":true}', 200);
      });

      await api.reorderPlaylist('pl-1', <String>['s-2', 's-1'], 2);

      expect(bodies, hasLength(2));
      expect(jsonDecode(bodies.first! as String),
          <String, dynamic>{'songIndexesToRemove': <int>[0, 1]});
      expect(jsonDecode(bodies.last! as String),
          <String, dynamic>{'songIdsToAdd': <String>['s-2', 's-1']});
    });
  });

  group('restore', () {
    test('sans session persistée, restore rend false', () async {
      expect(await api.restore(), isFalse);
    });

    test('une session valide est rechargée sans appel réseau', () async {
      when(() => storage.readAll()).thenAnswer((_) async => <String, String>{
            'yd_token': 'jwt-9',
            'yd_username': 'hugues',
            'yd_password': 'secret',
            'yd_base_url': base,
            'yd_expires_at':
                DateTime.now().add(const Duration(days: 5)).toIso8601String(),
          });

      expect(await api.restore(), isTrue);
      expect(api.token, 'jwt-9');
      expect(api.username, 'hugues');
      verifyNever(() => http_.post(any(), headers: any(named: 'headers'), body: any(named: 'body')));
    });

    test('une session proche de l’échéance est renouvelée', () async {
      when(() => storage.readAll()).thenAnswer((_) async => <String, String>{
            'yd_token': 'jwt-old',
            'yd_username': 'hugues',
            'yd_password': 'secret',
            'yd_base_url': base,
            'yd_expires_at':
                DateTime.now().add(const Duration(hours: 2)).toIso8601String(),
          });
      stubPost(<http.Response>[loginOk(token: 'jwt-new')]);

      expect(await api.restore(), isTrue);
      expect(api.token, 'jwt-new');
    });
  });
}
