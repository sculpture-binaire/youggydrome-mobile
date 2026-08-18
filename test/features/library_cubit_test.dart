import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:youggydrome_mobile/features/library/presentation/bloc/library_cubit.dart';
import 'package:youggydrome_mobile/shared/api/api_client.dart';
import 'package:youggydrome_mobile/shared/data/library_scope.dart';
import 'package:youggydrome_mobile/shared/models/search_result.dart';
import 'package:youggydrome_mobile/shared/models/subsonic_album.dart';
import 'package:youggydrome_mobile/shared/models/subsonic_artist.dart';
import 'package:youggydrome_mobile/shared/models/subsonic_playlist.dart';

class MockApiClient extends Mock implements ApiClient {}

class MockLibraryScope extends Mock implements LibraryScope {}

List<SubsonicAlbum> albums(int count, {int from = 0}) {
  return List<SubsonicAlbum>.generate(
    count,
    (int i) => SubsonicAlbum(id: 'al-${from + i}', name: 'Album ${from + i}'),
    growable: false,
  );
}

void main() {
  late MockApiClient api;
  late MockLibraryScope scope;

  setUp(() {
    api = MockApiClient();
    scope = MockLibraryScope();
    when(() => scope.musicFolderId()).thenAnswer((_) async => '1');
    when(() => api.artistIndex(musicFolderId: any(named: 'musicFolderId')))
        .thenAnswer((_) async => const <ArtistIndexEntry>[
              ArtistIndexEntry(
                letter: 'I',
                artists: <SubsonicArtist>[
                  SubsonicArtist(id: 'ar-1', name: 'Indochine'),
                  SubsonicArtist(id: 'ar-2', name: 'Interpol'),
                ],
              ),
            ]);
    when(() => api.playlists()).thenAnswer(
      (_) async => const <SubsonicPlaylist>[SubsonicPlaylist(id: 'pl-1', name: 'Workout')],
    );
    when(() => api.starred(musicFolderId: any(named: 'musicFolderId')))
        .thenAnswer((_) async => MixedContent.empty);
  });

  /// Programme la première page (alphabétique) et les essentiels (frequent).
  void stubAlbumPages({required int firstPage}) {
    when(() => api.albums(
          type: 'alphabeticalByName',
          size: any(named: 'size'),
          offset: any(named: 'offset'),
          musicFolderId: any(named: 'musicFolderId'),
        )).thenAnswer((Invocation invocation) async {
      final int offset = invocation.namedArguments[const Symbol('offset')] as int? ?? 0;
      if (offset == 0) return albums(firstPage);
      return albums(5, from: offset);
    });
    when(() => api.albums(
          type: 'frequent',
          size: any(named: 'size'),
          musicFolderId: any(named: 'musicFolderId'),
        )).thenAnswer((_) async => albums(3, from: 100));
  }

  blocTest<LibraryCubit, LibraryState>(
    'agrège les quatre onglets et calcule les compteurs',
    build: () {
      stubAlbumPages(firstPage: LibraryCubit.pageSize);
      return LibraryCubit(api: api, scope: scope);
    },
    act: (LibraryCubit cubit) => cubit.load(),
    skip: 1,
    expect: () => <Matcher>[
      isA<LibraryState>()
          .having((LibraryState s) => s.status, 'statut', LibraryStatus.ready)
          .having((LibraryState s) => s.albums, 'albums', hasLength(LibraryCubit.pageSize))
          .having((LibraryState s) => s.artistCount, 'nb artistes', 2)
          .having((LibraryState s) => s.playlists, 'playlists', hasLength(1))
          .having((LibraryState s) => s.essentials, 'essentiels', hasLength(3))
          // Une page pleine signifie qu'il reste probablement des albums.
          .having((LibraryState s) => s.hasMoreAlbums, 'reste des albums', isTrue)
          .having((LibraryState s) => s.albumCountLabel, 'libellé', '30+'),
    ],
  );

  blocTest<LibraryCubit, LibraryState>(
    'une page incomplète marque la fin de la pagination',
    build: () {
      stubAlbumPages(firstPage: 12);
      return LibraryCubit(api: api, scope: scope);
    },
    act: (LibraryCubit cubit) => cubit.load(),
    skip: 1,
    expect: () => <Matcher>[
      isA<LibraryState>()
          .having((LibraryState s) => s.hasMoreAlbums, 'reste des albums', isFalse)
          .having((LibraryState s) => s.albumCountLabel, 'libellé', '12'),
    ],
  );

  blocTest<LibraryCubit, LibraryState>(
    'loadMoreAlbums ajoute la page suivante au décalage courant',
    build: () {
      stubAlbumPages(firstPage: LibraryCubit.pageSize);
      return LibraryCubit(api: api, scope: scope);
    },
    act: (LibraryCubit cubit) async {
      await cubit.load();
      await cubit.loadMoreAlbums();
    },
    expect: () => <Matcher>[
      isA<LibraryState>().having((LibraryState s) => s.status, 'statut', LibraryStatus.loading),
      isA<LibraryState>().having((LibraryState s) => s.status, 'statut', LibraryStatus.ready),
      isA<LibraryState>().having((LibraryState s) => s.loadingMore, 'en cours', isTrue),
      isA<LibraryState>()
          .having((LibraryState s) => s.albums, 'albums', hasLength(35))
          .having((LibraryState s) => s.hasMoreAlbums, 'reste des albums', isFalse)
          .having((LibraryState s) => s.loadingMore, 'en cours', isFalse),
    ],
    verify: (LibraryCubit cubit) {
      verify(() => api.albums(
            type: 'alphabeticalByName',
            size: LibraryCubit.pageSize,
            offset: LibraryCubit.pageSize,
            musicFolderId: '1',
          )).called(1);
    },
  );

  blocTest<LibraryCubit, LibraryState>(
    'ne pagine plus quand la fin est atteinte',
    build: () {
      stubAlbumPages(firstPage: 5);
      return LibraryCubit(api: api, scope: scope);
    },
    act: (LibraryCubit cubit) async {
      await cubit.load();
      await cubit.loadMoreAlbums();
    },
    skip: 2,
    expect: () => <Matcher>[],
  );

  blocTest<LibraryCubit, LibraryState>(
    'échec global si aucune section ne répond',
    build: () {
      when(() => api.albums(
            type: any(named: 'type'),
            size: any(named: 'size'),
            offset: any(named: 'offset'),
            musicFolderId: any(named: 'musicFolderId'),
          )).thenThrow(ApiException('KO'));
      when(() => api.artistIndex(musicFolderId: any(named: 'musicFolderId')))
          .thenThrow(ApiException('KO'));
      when(() => api.playlists()).thenThrow(ApiException('KO'));
      when(() => api.starred(musicFolderId: any(named: 'musicFolderId')))
          .thenThrow(ApiException('KO'));
      return LibraryCubit(api: api, scope: scope);
    },
    act: (LibraryCubit cubit) => cubit.load(),
    skip: 1,
    expect: () => <Matcher>[
      isA<LibraryState>()
          .having((LibraryState s) => s.status, 'statut', LibraryStatus.failed)
          .having((LibraryState s) => s.errorMessage, 'erreur', 'Serveur injoignable.'),
    ],
  );

  blocTest<LibraryCubit, LibraryState>(
    'selectTab change d’onglet sans recharger',
    build: () => LibraryCubit(api: api, scope: scope),
    act: (LibraryCubit cubit) => cubit.selectTab(LibraryTab.favorites),
    expect: () => <Matcher>[
      isA<LibraryState>().having((LibraryState s) => s.tab, 'onglet', LibraryTab.favorites),
    ],
    verify: (LibraryCubit cubit) {
      verifyNever(() => api.playlists());
    },
  );
}
