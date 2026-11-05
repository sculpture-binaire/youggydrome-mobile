import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:mocktail/mocktail.dart';
import 'package:youggydrome_mobile/shared/audio/youggy_audio_handler.dart';

class MockAudioPlayer extends Mock implements AudioPlayer {}

/// Récepteur factice : enregistre les commandes reçues, dans l'ordre.
class RecordingTarget implements RemotePlaybackTarget {
  final List<String> calls = <String>[];

  @override
  Future<void> remotePlay() async => calls.add('play');

  @override
  Future<void> remotePause() async => calls.add('pause');

  @override
  Future<void> remoteNext() async => calls.add('next');

  @override
  Future<void> remotePrevious() async => calls.add('previous');

  @override
  Future<void> remoteSeek(Duration position) async =>
      calls.add('seek:${position.inSeconds}');

  @override
  Future<void> remoteSkipToIndex(int index) async => calls.add('skipTo:$index');

  @override
  Future<void> remoteStop() async => calls.add('stop');

  @override
  Future<void> remoteSetVolume(double volume) async =>
      calls.add('volume:$volume');
}

MediaItem itemOf(String songId) => MediaItem(
  id: 'https://example/stream/$songId',
  title: 'Titre $songId',
  extras: <String, dynamic>{'songId': songId},
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockAudioPlayer player;
  late YouggyAudioHandler handler;
  late RecordingTarget target;

  setUpAll(() {
    registerFallbackValue(Duration.zero);
    registerFallbackValue(<AudioSource>[]);
  });

  setUp(() {
    player = MockAudioPlayer();
    when(
      () => player.playbackEventStream,
    ).thenAnswer((_) => const Stream<PlaybackEvent>.empty());
    when(
      () => player.currentIndexStream,
    ).thenAnswer((_) => const Stream<int?>.empty());
    when(
      () => player.playerStateStream,
    ).thenAnswer((_) => const Stream<PlayerState>.empty());
    when(() => player.playing).thenReturn(false);
    when(() => player.currentIndex).thenReturn(0);
    when(() => player.position).thenReturn(Duration.zero);
    when(() => player.volume).thenReturn(1);
    when(() => player.play()).thenAnswer((_) async {});
    when(() => player.pause()).thenAnswer((_) async {});
    when(() => player.seekToNext()).thenAnswer((_) async {});
    when(() => player.seekToPrevious()).thenAnswer((_) async {});
    when(
      () => player.seek(any(), index: any(named: 'index')),
    ).thenAnswer((_) async {});
    when(
      () => player.setAudioSources(
        any(),
        initialIndex: any(named: 'initialIndex'),
        initialPosition: any(named: 'initialPosition'),
      ),
    ).thenAnswer((_) async => null);

    handler = YouggyAudioHandler(player: player);
    target = RecordingTarget();
  });

  group('sortie locale (aucune diffusion)', () {
    test('charger une file démarre la lecture sur le téléphone', () async {
      await handler.loadQueue(<MediaItem>[itemOf('s1'), itemOf('s2')]);
      verify(() => player.play()).called(1);
    });

    test('play et pause pilotent le lecteur local', () async {
      await handler.play();
      await handler.pause();
      verify(() => player.play()).called(1);
      verify(() => player.pause()).called(1);
    });
  });

  group('sortie déportée (diffusion Cast)', () {
    setUp(() async {
      await handler.setRemoteTarget(target);
      clearInteractions(player);
    });

    test('déporter la sortie met le lecteur local en pause', () async {
      final YouggyAudioHandler fresh = YouggyAudioHandler(player: player);
      await fresh.setRemoteTarget(target);
      verify(() => player.pause()).called(1);
    });

    test(
      'charger une file ne démarre PAS la lecture sur le téléphone',
      () async {
        await handler.loadQueue(<MediaItem>[itemOf('s1'), itemOf('s2')]);
        verifyNever(() => player.play());
      },
    );

    test(
      'la file est tout de même préparée localement pour la reprise',
      () async {
        await handler.loadQueue(<MediaItem>[
          itemOf('s1'),
          itemOf('s2'),
        ], startIndex: 1);
        expect(handler.queue.value.length, 2);
        expect(handler.mediaItem.value?.extras?['songId'], 's2');
        verify(
          () => player.setAudioSources(
            any(),
            initialIndex: 1,
            initialPosition: any(named: 'initialPosition'),
          ),
        ).called(1);
      },
    );

    test(
      'play, pause, suivant, précédent et seek partent vers le récepteur',
      () async {
        await handler.play();
        await handler.pause();
        await handler.skipToNext();
        await handler.skipToPrevious();
        await handler.seek(const Duration(seconds: 42));

        expect(target.calls, <String>[
          'play',
          'pause',
          'next',
          'previous',
          'seek:42',
        ]);
        verifyNever(() => player.play());
        verifyNever(() => player.pause());
        verifyNever(() => player.seekToNext());
      },
    );

    test(
      'choisir un titre dans la file relance le récepteur, pas le téléphone',
      () async {
        await handler.loadQueue(<MediaItem>[
          itemOf('s1'),
          itemOf('s2'),
          itemOf('s3'),
        ]);
        await handler.skipToQueueItem(2);

        expect(target.calls, contains('skipTo:2'));
        verifyNever(() => player.play());
      },
    );

    test('l’état du récepteur alimente la notification système', () async {
      handler.publishRemoteState(
        playing: true,
        position: const Duration(seconds: 12),
      );

      expect(handler.playbackState.value.playing, isTrue);
      expect(
        handler.playbackState.value.updatePosition,
        const Duration(seconds: 12),
      );
      expect(
        handler.playbackState.value.processingState,
        AudioProcessingState.ready,
      );
    });

    test(
      'rendre la main au lecteur local rétablit les commandes locales',
      () async {
        await handler.setRemoteTarget(null);
        await handler.play();

        expect(target.calls, isEmpty);
        verify(() => player.play()).called(1);
      },
    );
  });
}
