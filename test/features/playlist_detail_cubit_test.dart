import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:youggydrome_mobile/features/playlist/presentation/bloc/playlist_detail_cubit.dart';
import 'package:youggydrome_mobile/shared/api/api_client.dart';
import 'package:youggydrome_mobile/shared/models/subsonic_playlist.dart';
import 'package:youggydrome_mobile/shared/models/subsonic_song.dart';

class MockApiClient extends Mock implements ApiClient {}

const SubsonicPlaylist playlist = SubsonicPlaylist(
  id: 'pl-1',
  name: 'Mix Indochine',
  songCount: 3,
  entries: <SubsonicSong>[
    SubsonicSong(id: 's-1', title: 'A'),
    SubsonicSong(id: 's-2', title: 'B'),
    SubsonicSong(id: 's-3', title: 'C'),
  ],
);

List<String> titles(PlaylistDetailState state) {
  return state.playlist!.entries.map((SubsonicSong s) => s.title).toList(growable: false);
}

void main() {
  late MockApiClient api;

  setUp(() {
    api = MockApiClient();
    when(() => api.playlist('pl-1')).thenAnswer((_) async => playlist);
  });

  blocTest<PlaylistDetailCubit, PlaylistDetailState>(
    'charge la playlist et ses titres',
    build: () => PlaylistDetailCubit(api: api, playlistId: 'pl-1'),
    act: (PlaylistDetailCubit cubit) => cubit.load(),
    skip: 1,
    expect: () => <Matcher>[
      isA<PlaylistDetailState>()
          .having((PlaylistDetailState s) => s.status, 'statut', PlaylistStatus.ready)
          .having(titles, 'titres', <String>['A', 'B', 'C']),
    ],
  );

  blocTest<PlaylistDetailCubit, PlaylistDetailState>(
    'un déplacement réordonne localement puis réécrit la playlist',
    build: () {
      when(() => api.reorderPlaylist('pl-1', any(), any())).thenAnswer((_) async {});
      return PlaylistDetailCubit(api: api, playlistId: 'pl-1');
    },
    act: (PlaylistDetailCubit cubit) async {
      await cubit.load();
      await cubit.move(2, 0);
    },
    skip: 2,
    expect: () => <Matcher>[
      isA<PlaylistDetailState>()
          .having(titles, 'titres', <String>['C', 'A', 'B'])
          .having((PlaylistDetailState s) => s.saving, 'écriture', isTrue),
      isA<PlaylistDetailState>().having((PlaylistDetailState s) => s.saving, 'écriture', isFalse),
    ],
    verify: (PlaylistDetailCubit cubit) {
      verify(() => api.reorderPlaylist('pl-1', <String>['s-3', 's-1', 's-2'], 3)).called(1);
    },
  );

  blocTest<PlaylistDetailCubit, PlaylistDetailState>(
    'un échec de réordonnancement restaure l’ordre précédent',
    build: () {
      when(() => api.reorderPlaylist('pl-1', any(), any()))
          .thenThrow(ApiException('Écriture refusée.'));
      return PlaylistDetailCubit(api: api, playlistId: 'pl-1');
    },
    act: (PlaylistDetailCubit cubit) async {
      await cubit.load();
      await cubit.move(0, 2);
    },
    skip: 3,
    expect: () => <Matcher>[
      isA<PlaylistDetailState>()
          .having(titles, 'titres', <String>['A', 'B', 'C'])
          .having((PlaylistDetailState s) => s.errorMessage, 'erreur', 'Écriture refusée.'),
    ],
  );

  blocTest<PlaylistDetailCubit, PlaylistDetailState>(
    'le retrait d’un titre envoie son index',
    build: () {
      when(() => api.updatePlaylist('pl-1', songIndexesToRemove: any(named: 'songIndexesToRemove')))
          .thenAnswer((_) async {});
      return PlaylistDetailCubit(api: api, playlistId: 'pl-1');
    },
    act: (PlaylistDetailCubit cubit) async {
      await cubit.load();
      await cubit.removeAt(1);
    },
    skip: 2,
    expect: () => <Matcher>[
      isA<PlaylistDetailState>().having(titles, 'titres', <String>['A', 'C']),
      isA<PlaylistDetailState>().having((PlaylistDetailState s) => s.saving, 'écriture', isFalse),
    ],
    verify: (PlaylistDetailCubit cubit) {
      verify(() => api.updatePlaylist('pl-1', songIndexesToRemove: <int>[1])).called(1);
    },
  );

  blocTest<PlaylistDetailCubit, PlaylistDetailState>(
    'un déplacement hors bornes est ignoré',
    build: () => PlaylistDetailCubit(api: api, playlistId: 'pl-1'),
    act: (PlaylistDetailCubit cubit) async {
      await cubit.load();
      await cubit.move(0, 9);
    },
    skip: 2,
    expect: () => <Matcher>[],
  );

  blocTest<PlaylistDetailCubit, PlaylistDetailState>(
    'la suppression bascule en état supprimé',
    build: () {
      when(() => api.deletePlaylist('pl-1')).thenAnswer((_) async {});
      return PlaylistDetailCubit(api: api, playlistId: 'pl-1');
    },
    act: (PlaylistDetailCubit cubit) async {
      await cubit.load();
      await cubit.delete();
    },
    skip: 3,
    expect: () => <Matcher>[
      isA<PlaylistDetailState>()
          .having((PlaylistDetailState s) => s.status, 'statut', PlaylistStatus.deleted),
    ],
  );

  blocTest<PlaylistDetailCubit, PlaylistDetailState>(
    'le renommage relit la playlist',
    build: () {
      when(() => api.updatePlaylist('pl-1', name: 'Nouveau nom')).thenAnswer((_) async {});
      return PlaylistDetailCubit(api: api, playlistId: 'pl-1');
    },
    act: (PlaylistDetailCubit cubit) async {
      await cubit.load();
      await cubit.rename('  Nouveau nom  ');
    },
    verify: (PlaylistDetailCubit cubit) {
      verify(() => api.updatePlaylist('pl-1', name: 'Nouveau nom')).called(1);
      verify(() => api.playlist('pl-1')).called(2);
    },
  );
}
