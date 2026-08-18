import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:youggydrome_mobile/features/search/presentation/bloc/search_bloc.dart';
import 'package:youggydrome_mobile/shared/api/api_client.dart';
import 'package:youggydrome_mobile/shared/data/library_scope.dart';
import 'package:youggydrome_mobile/shared/models/search_result.dart';
import 'package:youggydrome_mobile/shared/models/subsonic_album.dart';
import 'package:youggydrome_mobile/shared/models/subsonic_playlist.dart';

class MockApiClient extends Mock implements ApiClient {}

class MockLibraryScope extends Mock implements LibraryScope {}

const MixedContent results = MixedContent(
  albums: <SubsonicAlbum>[SubsonicAlbum(id: 'al-1', name: 'Paradize')],
);

void main() {
  late MockApiClient api;
  late MockLibraryScope scope;

  setUp(() {
    api = MockApiClient();
    scope = MockLibraryScope();
    when(() => scope.musicFolderId()).thenAnswer((_) async => '1');
    when(() => api.playlists()).thenAnswer(
      (_) async => const <SubsonicPlaylist>[
        SubsonicPlaylist(id: 'pl-1', name: 'Indochine Live'),
        SubsonicPlaylist(id: 'pl-2', name: 'Workout'),
      ],
    );
    when(() => api.search(any(), musicFolderId: any(named: 'musicFolderId')))
        .thenAnswer((_) async => results);
  });

  blocTest<SearchBloc, SearchState>(
    'une requête trop courte n’appelle pas l’API',
    build: () => SearchBloc(api: api, scope: scope),
    act: (SearchBloc bloc) => bloc.add(const SearchQueryChanged('i')),
    wait: SearchBloc.debounceDuration * 2,
    expect: () => <Matcher>[
      isA<SearchState>()
          .having((SearchState s) => s.status, 'statut', SearchStatus.idle)
          .having((SearchState s) => s.hasQuery, 'requête valide', isFalse),
    ],
    verify: (SearchBloc bloc) {
      verifyNever(() => api.search(any(), musicFolderId: any(named: 'musicFolderId')));
    },
  );

  blocTest<SearchBloc, SearchState>(
    'les frappes rapprochées ne déclenchent qu’une recherche',
    build: () => SearchBloc(api: api, scope: scope),
    act: (SearchBloc bloc) async {
      bloc.add(const SearchQueryChanged('ind'));
      bloc.add(const SearchQueryChanged('indo'));
      bloc.add(const SearchQueryChanged('indoch'));
    },
    wait: SearchBloc.debounceDuration * 3,
    verify: (SearchBloc bloc) {
      verify(() => api.search('indoch', musicFolderId: '1')).called(1);
      verifyNever(() => api.search('ind', musicFolderId: any(named: 'musicFolderId')));
    },
  );

  blocTest<SearchBloc, SearchState>(
    'filtre localement les playlists sur le nom',
    build: () => SearchBloc(api: api, scope: scope),
    act: (SearchBloc bloc) => bloc.add(const SearchQueryChanged('indochine')),
    wait: SearchBloc.debounceDuration * 2,
    skip: 1,
    expect: () => <Matcher>[
      isA<SearchState>()
          .having((SearchState s) => s.status, 'statut', SearchStatus.done)
          .having((SearchState s) => s.results.albums, 'albums', hasLength(1))
          .having((SearchState s) => s.playlists.map((SubsonicPlaylist p) => p.name),
              'playlists', <String>['Indochine Live']),
    ],
  );

  blocTest<SearchBloc, SearchState>(
    'changer de filtre ne relance pas la recherche',
    build: () => SearchBloc(api: api, scope: scope),
    act: (SearchBloc bloc) async {
      bloc.add(const SearchQueryChanged('indochine'));
      await Future<void>.delayed(SearchBloc.debounceDuration * 2);
      bloc.add(const SearchFilterChanged(SearchFilter.albums));
    },
    wait: SearchBloc.debounceDuration,
    verify: (SearchBloc bloc) {
      verify(() => api.search('indochine', musicFolderId: '1')).called(1);
      expect(bloc.state.filter, SearchFilter.albums);
      expect(bloc.state.results.albums, hasLength(1));
    },
  );

  blocTest<SearchBloc, SearchState>(
    'une erreur d’API est signalée sans vider la requête',
    build: () {
      when(() => api.search(any(), musicFolderId: any(named: 'musicFolderId')))
          .thenThrow(ApiException('Serveur injoignable.'));
      return SearchBloc(api: api, scope: scope);
    },
    act: (SearchBloc bloc) => bloc.add(const SearchQueryChanged('indochine')),
    wait: SearchBloc.debounceDuration * 2,
    skip: 1,
    expect: () => <Matcher>[
      isA<SearchState>()
          .having((SearchState s) => s.status, 'statut', SearchStatus.failed)
          .having((SearchState s) => s.errorMessage, 'erreur', 'Serveur injoignable.')
          .having((SearchState s) => s.query, 'requête', 'indochine'),
    ],
  );

  blocTest<SearchBloc, SearchState>(
    'charge tendances, découverte et genres une seule fois',
    build: () {
      when(() => api.albums(
            type: any(named: 'type'),
            size: any(named: 'size'),
            musicFolderId: any(named: 'musicFolderId'),
          )).thenAnswer((_) async => const <SubsonicAlbum>[SubsonicAlbum(id: 'a', name: 'A')]);
      when(() => api.genres()).thenAnswer(
        (_) async => const <SubsonicGenre>[SubsonicGenre(value: 'Rock', songCount: 10)],
      );
      return SearchBloc(api: api, scope: scope);
    },
    act: (SearchBloc bloc) async {
      bloc.add(const SearchSuggestionsRequested());
      await Future<void>.delayed(Duration.zero);
      bloc.add(const SearchSuggestionsRequested());
    },
    verify: (SearchBloc bloc) {
      verify(() => api.genres()).called(1);
      expect(bloc.state.trending, hasLength(1));
      expect(bloc.state.discovery, hasLength(1));
      expect(bloc.state.genres, hasLength(1));
    },
  );

  blocTest<SearchBloc, SearchState>(
    'l’effacement remet l’écran de suggestions',
    build: () => SearchBloc(api: api, scope: scope),
    seed: () => const SearchState(query: 'indochine', status: SearchStatus.done, results: results),
    act: (SearchBloc bloc) => bloc.add(const SearchCleared()),
    expect: () => <Matcher>[
      isA<SearchState>()
          .having((SearchState s) => s.query, 'requête', '')
          .having((SearchState s) => s.status, 'statut', SearchStatus.idle)
          .having((SearchState s) => s.results.isEmpty, 'résultats vides', isTrue),
    ],
  );

  group('SearchState.shows', () {
    test('le filtre « Tout » affiche toutes les sections', () {
      const SearchState state = SearchState();
      expect(state.shows(SearchFilter.albums), isTrue);
      expect(state.shows(SearchFilter.songs), isTrue);
    });

    test('un filtre précis masque les autres sections', () {
      const SearchState state = SearchState(filter: SearchFilter.artists);
      expect(state.shows(SearchFilter.artists), isTrue);
      expect(state.shows(SearchFilter.albums), isFalse);
    });
  });
}
