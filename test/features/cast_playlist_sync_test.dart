import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:just_audio/just_audio.dart';
import 'package:mocktail/mocktail.dart';
import 'package:youggydrome_mobile/shared/audio/youggy_audio_handler.dart';
import 'package:youggydrome_mobile/shared/cast/cast_cubit.dart';
import 'package:youggydrome_mobile/shared/cast/cast_models.dart';
import 'package:youggydrome_mobile/features/player/presentation/bloc/player_cubit.dart'
    as ui;
import 'package:youggydrome_mobile/shared/audio/playback_service.dart';
import 'package:youggydrome_mobile/shared/audio/queue_sync_service.dart';
import 'package:youggydrome_mobile/core/di/injection.dart';
import 'package:youggydrome_mobile/core/widgets/media_cards.dart';
import 'package:youggydrome_mobile/shared/api/api_client.dart';
import 'package:youggydrome_mobile/shared/models/subsonic_album.dart';
import 'package:youggydrome_mobile/shared/models/subsonic_playlist.dart';
import 'package:youggydrome_mobile/shared/models/subsonic_song.dart';
import 'package:youggydrome_mobile/features/album/presentation/pages/album_page.dart';
import 'package:youggydrome_mobile/features/playlist/presentation/pages/playlist_page.dart';
import 'package:youggydrome_mobile/features/player/presentation/pages/player_page.dart';

import '../audio/remote_output_test.dart' show MockAudioPlayer, itemOf;
import 'cast_switch_test.dart' show MockCastService, MockApiClient;

class MockPlaybackService extends Mock implements PlaybackService {}

class MockQueueSyncService extends Mock implements QueueSyncService {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late MockAudioPlayer player;
  late MockCastService service;
  late YouggyAudioHandler handler;
  late CastCubit cubit;
  late ui.PlayerCubit playerCubit;
  late MockApiClient api;
  late StreamController<Map<String, dynamic>> events;
  late StreamController<int?> localIndices;
  final List<MediaItem> album = <MediaItem>[
    itemOf('s1'),
    itemOf('s2'),
    itemOf('s3'),
  ];

  Future<void> flush() => Future<void>.delayed(Duration.zero);

  setUpAll(() {
    registerFallbackValue(<AudioSource>[]);
    registerFallbackValue(<CastTrack>[]);
    registerFallbackValue(Duration.zero);
  });

  setUp(() async {
    player = MockAudioPlayer();
    service = MockCastService();
    api = MockApiClient();
    events = StreamController<Map<String, dynamic>>.broadcast();
    localIndices = StreamController<int?>.broadcast();
    when(
      () => player.playbackEventStream,
    ).thenAnswer((_) => const Stream<PlaybackEvent>.empty());
    when(
      () => player.currentIndexStream,
    ).thenAnswer((_) => localIndices.stream);
    when(
      () => player.playerStateStream,
    ).thenAnswer((_) => const Stream<PlayerState>.empty());
    when(() => player.position).thenReturn(Duration.zero);
    when(() => player.volume).thenReturn(0.7);
    when(() => player.setVolume(any())).thenAnswer((_) async {});
    when(() => player.pause()).thenAnswer((_) async {});
    when(() => player.dispose()).thenAnswer((_) async {});
    when(() => player.playing).thenReturn(false);
    when(() => player.play()).thenAnswer((_) async {});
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
    when(() => service.isSupported).thenReturn(true);
    when(() => service.events()).thenAnswer((_) => events.stream);
    when(() => service.initialize()).thenAnswer((_) async => true);
    when(() => service.setVolume(any())).thenAnswer((_) async {});
    when(
      () => service.loadQueue(
        tracks: any(named: 'tracks'),
        startIndex: any(named: 'startIndex'),
        startAtMs: any(named: 'startAtMs'),
      ),
    ).thenAnswer((_) async {});
    when(() => api.castToken()).thenAnswer((_) async => 'token');
    when(
      () => api.castStreamUrl(any(), any()),
    ).thenReturn('https://example/stream');
    handler = YouggyAudioHandler(player: player);
    playerCubit = ui.PlayerCubit(
      handler: handler,
      playback: MockPlaybackService(),
      queueSync: MockQueueSyncService(),
    );
    await handler.loadQueue(album, autoPlay: false);
    cubit = CastCubit(service: service, handler: handler, api: api);
    await flush();
    events.add(<String, dynamic>{
      'type': 'connected',
      'deviceName': 'Google Home',
    });
    await flush();
    clearInteractions(service);
  });

  tearDown(() async {
    await playerCubit.close();
    await cubit.close();
    await events.close();
    await localIndices.close();
    await handler.shutdown();
  });

  Future<void> receiverPlays(String songId) async {
    events.add(<String, dynamic>{
      'type': 'media',
      'contentId': songId,
      'isPlaying': true,
      'positionMs': 1200,
      'durationMs': 180000,
    });
    await flush();
  }

  test(
    'automatic receiver advance updates current track, queue index and position',
    () async {
      final List<MediaItem?> changes = <MediaItem?>[];
      final sub = handler.trackChanges.listen(changes.add);
      await receiverPlays('s2');
      await receiverPlays('s2');
      expect(handler.mediaItem.value?.title, 'Titre s2');
      expect(handler.playbackState.value.queueIndex, 1);
      expect(playerCubit.state.currentSongId, 's2');
      expect(playerCubit.state.queueIndex, 1);
      expect(
        handler.playbackState.value.updatePosition,
        const Duration(milliseconds: 1200),
      );
      expect(changes.map((item) => item?.title), <String>['Titre s2']);
      verifyNever(
        () => service.loadQueue(
          tracks: any(named: 'tracks'),
          startIndex: any(named: 'startIndex'),
          startAtMs: any(named: 'startAtMs'),
        ),
      );
      await sub.cancel();
    },
  );

  test(
    'player volume controls the receiver and preserves local volume',
    () async {
      await playerCubit.setVolume(0.35);
      verify(() => service.setVolume(0.35)).called(1);
      verifyNever(() => player.setVolume(any()));
      expect(playerCubit.state.volume, 0.35);
    },
  );

  test(
    'receiver volume updates the player and Android volume controls',
    () async {
      events.add(<String, dynamic>{'type': 'volume', 'volume': 0.42});
      await flush();
      expect(playerCubit.state.volume, 0.42);
      final info =
          handler.androidPlaybackInfo.value as RemoteAndroidPlaybackInfo;
      expect(info.volume, 42);
      expect(info.maxVolume, 100);
      expect(info.volumeControlType, AndroidVolumeControlType.absolute);
    },
  );

  test(
    'hardware volume buttons adjust receiver volume within bounds',
    () async {
      events.add(<String, dynamic>{'type': 'volume', 'volume': 0.98});
      await flush();
      await handler.androidAdjustRemoteVolume(AndroidVolumeDirection.raise);
      await handler.androidAdjustRemoteVolume(AndroidVolumeDirection.lower);
      await handler.androidSetRemoteVolume(-10);
      await flush();
      verifyInOrder(<void Function()>[
        () => service.setVolume(1.0),
        () => service.setVolume(0.95),
        () => service.setVolume(0.0),
      ]);
      verifyNever(() => player.setVolume(any()));
      expect(playerCubit.state.volume, 0.0);
    },
  );

  test(
    'selecting track three in the same album sends a new receiver request',
    () async {
      await handler.loadQueue(album, startIndex: 2);
      await flush();
      verify(
        () => service.loadQueue(
          tracks: any(named: 'tracks'),
          startIndex: 2,
          startAtMs: 0,
        ),
      ).called(1);
      verifyNever(() => player.play());
    },
  );

  test('local index events cannot overwrite the receiver track', () async {
    await receiverPlays('s2');
    localIndices.add(0);
    await flush();
    expect(handler.mediaItem.value?.title, 'Titre s2');
  });

  test(
    'queue update preserves the receiver track and position after advancing',
    () async {
      await receiverPlays('s2');
      handler.queue.add(<MediaItem>[...album, itemOf('s4')]);
      await flush();
      verify(
        () => service.loadQueue(
          tracks: any(named: 'tracks'),
          startIndex: 1,
          startAtMs: 1200,
        ),
      ).called(1);
    },
  );

  test('unknown receiver content does not replace the current track', () async {
    await receiverPlays('unknown');
    expect(handler.mediaItem.value?.title, 'Titre s1');
  });

  test(
    'disconnect restores local volume and ignores stale receiver volume',
    () async {
      await playerCubit.setVolume(0.35);
      events.add(<String, dynamic>{'type': 'disconnected', 'positionMs': 0});
      await flush();
      events.add(<String, dynamic>{'type': 'volume', 'volume': 0.9});
      await flush();
      expect(
        handler.androidPlaybackInfo.value,
        isA<LocalAndroidPlaybackInfo>(),
      );
      expect(playerCubit.state.volume, 0.7);
    },
  );

  Future<void> pumpPage(WidgetTester tester, Widget page) async {
    await tester.binding.setSurfaceSize(const Size(800, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    sl.registerSingleton<ApiClient>(api);
    addTearDown(() => sl.reset());
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<ui.PlayerCubit>.value(value: playerCubit),
          BlocProvider<CastCubit>.value(value: cubit),
        ],
        child: MaterialApp(home: page),
      ),
    );
    await tester.pump();
  }

  for (final bool playlist in <bool>[false, true]) {
    testWidgets(
      '${playlist ? 'playlist' : 'album'} highlights the receiver track after automatic advance',
      (WidgetTester tester) async {
        const songs = <SubsonicSong>[
          SubsonicSong(id: 's1', title: 'Titre s1', coverArt: ''),
          SubsonicSong(id: 's2', title: 'Titre s2', coverArt: ''),
          SubsonicSong(id: 's3', title: 'Titre s3', coverArt: ''),
        ];
        when(() => api.album('album')).thenAnswer(
          (_) async => const SubsonicAlbum(
            id: 'album',
            name: 'Album',
            coverArt: '',
            songs: songs,
          ),
        );
        when(() => api.playlist('playlist')).thenAnswer(
          (_) async => const SubsonicPlaylist(
            id: 'playlist',
            name: 'Playlist',
            entries: songs,
          ),
        );
        await pumpPage(
          tester,
          playlist
              ? const PlaylistPage(playlistId: 'playlist')
              : const AlbumPage(albumId: 'album'),
        );
        List<String> selected() => tester
            .widgetList<SongTile>(find.byType(SongTile))
            .where((tile) => tile.playing)
            .map((tile) => tile.song.id)
            .toList();
        expect(selected(), <String>['s1']);
        await tester.runAsync(() => receiverPlays('s2'));
        expect(playerCubit.state.currentSongId, 's2');
        await tester.pump();
        await tester.pump();
        expect(selected(), <String>['s2']);
      },
    );
  }

  testWidgets('open volume slider follows receiver volume changes', (
    WidgetTester tester,
  ) async {
    await pumpPage(tester, const PlayerPage());
    await tester.tap(find.text('Volume'));
    await tester.pumpAndSettle();
      await tester.runAsync(() async {
        events.add(<String, dynamic>{'type': 'volume', 'volume': 0.42});
        await flush();
      });
    await tester.pump();
    await tester.pump();
    // One slider is the timeline, the other is the open volume control.
    expect(tester.widget<Slider>(find.byType(Slider).last).value, 0.42);
  });
}
