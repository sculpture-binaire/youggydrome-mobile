import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rxdart/rxdart.dart';
import 'package:youggydrome_mobile/shared/api/api_client.dart';
import 'package:youggydrome_mobile/shared/audio/youggy_audio_handler.dart';
import 'package:youggydrome_mobile/shared/cast/cast_cubit.dart';
import 'package:youggydrome_mobile/shared/cast/cast_models.dart';
import 'package:youggydrome_mobile/shared/cast/cast_service.dart';

class MockCastService extends Mock implements CastService {}

class MockApiClient extends Mock implements ApiClient {}

/// Handler factice : expose les flux réellement lus par le cubit et retient la
/// cible distante qu'on lui branche.
class FakeHandler extends Mock implements YouggyAudioHandler {
  final BehaviorSubject<List<MediaItem>> _queue =
      BehaviorSubject<List<MediaItem>>.seeded(const <MediaItem>[]);
  final BehaviorSubject<MediaItem?> _mediaItem =
      BehaviorSubject<MediaItem?>.seeded(null);

  RemotePlaybackTarget? remoteTarget;
  final List<String> published = <String>[];

  @override
  BehaviorSubject<List<MediaItem>> get queue => _queue;

  @override
  BehaviorSubject<MediaItem?> get mediaItem => _mediaItem;

  @override
  Duration get position => Duration.zero;

  @override
  Future<void> setRemoteTarget(RemotePlaybackTarget? target) async {
    remoteTarget = target;
  }

  @override
  void publishRemoteState({
    required bool playing,
    required Duration position,
    String? songId,
  }) {
    published.add('${playing ? 'play' : 'pause'}@${position.inSeconds}');
  }

  /// Simule `loadQueue` : `mediaItem` est bien mis à jour de façon synchrone.
  void loadForTest(List<MediaItem> items, {int startIndex = 0}) {
    _mediaItem.add(items[startIndex]);
    _queue.add(items);
  }
}

MediaItem itemOf(String songId) => MediaItem(
  id: 'https://example/stream/$songId',
  title: 'Titre $songId',
  extras: <String, dynamic>{'songId': songId, 'artworkId': 'art-$songId'},
);

void main() {
  late MockCastService service;
  late MockApiClient api;
  late FakeHandler handler;
  late StreamController<Map<String, dynamic>> events;
  late CastCubit cubit;

  setUpAll(() {
    registerFallbackValue(<CastTrack>[]);
    registerFallbackValue(Duration.zero);
  });

  setUp(() async {
    service = MockCastService();
    api = MockApiClient();
    handler = FakeHandler();
    events = StreamController<Map<String, dynamic>>.broadcast();

    when(() => service.isSupported).thenReturn(true);
    when(() => service.events()).thenAnswer((_) => events.stream);
    when(() => service.initialize()).thenAnswer((_) async => true);
    when(() => service.stop()).thenAnswer((_) async {});
    when(() => service.play()).thenAnswer((_) async {});
    when(() => service.pause()).thenAnswer((_) async {});
    when(() => api.castToken()).thenAnswer((_) async => 'cast-jwt');
    when(
      () => api.castStreamUrl(any(), any()),
    ).thenReturn('https://example/stream?auth=cast-jwt');
    when(
      () => api.castCoverArtUrl(any(), any(), size: any(named: 'size')),
    ).thenReturn('https://example/cover?auth=cast-jwt');
    when(
      () => service.loadQueue(
        tracks: any(named: 'tracks'),
        startIndex: any(named: 'startIndex'),
        startAtMs: any(named: 'startAtMs'),
      ),
    ).thenAnswer((_) async {});

    cubit = CastCubit(service: service, handler: handler, api: api);
    await Future<void>.delayed(Duration.zero);
  });

  tearDown(() async {
    await cubit.close();
    await events.close();
  });

  Future<void> connect() async {
    events.add(<String, dynamic>{
      'type': 'connected',
      'deviceName': 'Google-Home-Cuisine',
    });
    await Future<void>.delayed(Duration.zero);
  }

  test('la connexion déporte immédiatement la sortie du handler', () async {
    await connect();

    expect(handler.remoteTarget, same(cubit));
    expect(cubit.state.isConnected, isTrue);
    expect(cubit.state.deviceName, 'Google-Home-Cuisine');
  });

  test(
    'une file choisie pendant la diffusion part vers le récepteur',
    () async {
      await connect();
      handler.loadForTest(<MediaItem>[
        itemOf('s1'),
        itemOf('s2'),
        itemOf('s3'),
      ]);
      await Future<void>.delayed(Duration.zero);

      verify(
        () => service.loadQueue(
          tracks: any(named: 'tracks'),
          startIndex: 0,
          startAtMs: 0,
        ),
      ).called(1);
    },
  );

  test(
    'le récepteur démarre au titre choisi, pas au premier de la file',
    () async {
      await connect();
      handler.loadForTest(<MediaItem>[
        itemOf('s1'),
        itemOf('s2'),
        itemOf('s3'),
      ], startIndex: 2);
      await Future<void>.delayed(Duration.zero);

      // `player.currentIndex` serait encore périmé ici : c'est `mediaItem` qui fait foi.
      verify(
        () => service.loadQueue(
          tracks: any(named: 'tracks'),
          startIndex: 2,
          startAtMs: 0,
        ),
      ).called(1);
    },
  );

  test('vider la file coupe le récepteur', () async {
    await connect();
    handler.loadForTest(<MediaItem>[itemOf('s1')]);
    await Future<void>.delayed(Duration.zero);
    handler.queue.add(const <MediaItem>[]);
    await Future<void>.delayed(Duration.zero);

    verify(() => service.stop()).called(1);
  });

  test('les commandes du handler sont relayées au récepteur', () async {
    await connect();
    await cubit.remotePlay();
    await cubit.remotePause();

    verify(() => service.play()).called(1);
    verify(() => service.pause()).called(1);
  });

  test(
    'l’état du récepteur est recopié dans la notification système',
    () async {
      await connect();
      events.add(<String, dynamic>{
        'type': 'media',
        'isPlaying': true,
        'durationMs': 200000,
      });
      await Future<void>.delayed(Duration.zero);

      expect(handler.published, isNotEmpty);
      expect(handler.published.last, startsWith('play@'));
    },
  );

  test(
    'un échec de diffusion est signalé au lieu de laisser l’app muette',
    () async {
      when(
        () => api.castToken(),
      ).thenThrow(ApiException('Le serveur ne répond pas.'));

      await connect();
      handler.loadForTest(<MediaItem>[itemOf('s1')]);
      await Future<void>.delayed(Duration.zero);

      expect(cubit.state.errorMessage, isNotNull);
      expect(cubit.state.errorMessage, contains('Diffusion impossible'));
    },
  );

  test('la déconnexion rend la main au lecteur local', () async {
    await connect();
    handler.loadForTest(<MediaItem>[itemOf('s1')]);
    await Future<void>.delayed(Duration.zero);

    when(() => handler.skipToQueueItem(any())).thenAnswer((_) async {});
    when(() => handler.seek(any())).thenAnswer((_) async {});

    events.add(<String, dynamic>{
      'type': 'disconnected',
      'positionMs': 42000,
      'contentId': 's1',
    });
    await Future<void>.delayed(Duration.zero);

    expect(handler.remoteTarget, isNull);
    expect(cubit.state.isConnected, isFalse);
    verify(() => handler.seek(const Duration(milliseconds: 42000))).called(1);
  });
}
