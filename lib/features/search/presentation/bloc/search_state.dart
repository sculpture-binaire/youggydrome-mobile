part of 'search_bloc.dart';

enum SearchStatus { idle, searching, done, failed }

/// Onglets de filtrage des résultats (chips de la maquette).
enum SearchFilter { all, albums, artists, songs, playlists, genres }

class SearchState extends Equatable {
  const SearchState({
    this.query = '',
    this.status = SearchStatus.idle,
    this.filter = SearchFilter.all,
    this.results = MixedContent.empty,
    this.playlists = const <SubsonicPlaylist>[],
    this.trending = const <SubsonicAlbum>[],
    this.discovery = const <SubsonicAlbum>[],
    this.genres = const <SubsonicGenre>[],
    this.errorMessage,
  });

  final String query;
  final SearchStatus status;
  final SearchFilter filter;
  final MixedContent results;
  final List<SubsonicPlaylist> playlists;
  final List<SubsonicAlbum> trending;
  final List<SubsonicAlbum> discovery;
  final List<SubsonicGenre> genres;
  final String? errorMessage;

  bool get hasQuery => query.length >= SearchBloc.minQueryLength;
  bool get hasResults => !results.isEmpty || playlists.isNotEmpty;

  bool shows(SearchFilter section) => filter == SearchFilter.all || filter == section;

  SearchState copyWith({
    String? query,
    SearchStatus? status,
    SearchFilter? filter,
    MixedContent? results,
    List<SubsonicPlaylist>? playlists,
    List<SubsonicAlbum>? trending,
    List<SubsonicAlbum>? discovery,
    List<SubsonicGenre>? genres,
    String? errorMessage,
  }) {
    return SearchState(
      query: query ?? this.query,
      status: status ?? this.status,
      filter: filter ?? this.filter,
      results: results ?? this.results,
      playlists: playlists ?? this.playlists,
      trending: trending ?? this.trending,
      discovery: discovery ?? this.discovery,
      genres: genres ?? this.genres,
      errorMessage: errorMessage,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        query,
        status,
        filter,
        results,
        playlists,
        trending,
        discovery,
        genres,
        errorMessage,
      ];
}
