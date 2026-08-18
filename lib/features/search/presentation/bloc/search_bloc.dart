import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:rxdart/rxdart.dart';

import '../../../../shared/api/api_client.dart';
import '../../../../shared/data/library_scope.dart';
import '../../../../shared/models/search_result.dart';
import '../../../../shared/models/subsonic_album.dart';
import '../../../../shared/models/subsonic_playlist.dart';

part 'search_event.dart';
part 'search_state.dart';

/// Recherche globale, avec suggestions affichées avant toute saisie.
class SearchBloc extends Bloc<SearchEvent, SearchState> {
  SearchBloc({required ApiClient api, required LibraryScope scope})
      : _api = api,
        _scope = scope,
        super(const SearchState()) {
    on<SearchSuggestionsRequested>(_onSuggestions);
    on<SearchQueryChanged>(_onQuery, transformer: _debounce(debounceDuration));
    on<SearchFilterChanged>(_onFilter);
    on<SearchCleared>(_onCleared);
  }

  static const Duration debounceDuration = Duration(milliseconds: 300);
  static const int minQueryLength = 2;

  final ApiClient _api;
  final LibraryScope _scope;

  /// Une frappe annule la recherche précédente (`switchMap`) après une pause.
  static EventTransformer<E> _debounce<E>(Duration duration) {
    return (Stream<E> events, EventMapper<E> mapper) =>
        events.debounceTime(duration).switchMap(mapper);
  }

  Future<void> _onSuggestions(
      SearchSuggestionsRequested event, Emitter<SearchState> emit) async {
    if (state.trending.isNotEmpty) return;
    final String? folder = await _scope.musicFolderId();
    final List<Object?> results = await Future.wait<Object?>(<Future<Object?>>[
      _guard(() => _api.albums(type: 'frequent', size: 8, musicFolderId: folder)),
      _guard(() => _api.albums(type: 'random', size: 8, musicFolderId: folder)),
      _guard(_api.genres),
    ]);
    if (isClosed) return;
    emit(state.copyWith(
      trending: (results[0] as List<SubsonicAlbum>?) ?? const <SubsonicAlbum>[],
      discovery: (results[1] as List<SubsonicAlbum>?) ?? const <SubsonicAlbum>[],
      genres: (results[2] as List<SubsonicGenre>?) ?? const <SubsonicGenre>[],
    ));
  }

  Future<void> _onQuery(SearchQueryChanged event, Emitter<SearchState> emit) async {
    final String query = event.query.trim();
    if (query.length < minQueryLength) {
      emit(state.copyWith(
        query: query,
        status: SearchStatus.idle,
        results: MixedContent.empty,
        playlists: const <SubsonicPlaylist>[],
      ));
      return;
    }
    emit(state.copyWith(query: query, status: SearchStatus.searching, errorMessage: null));
    try {
      final String? folder = await _scope.musicFolderId();
      final MixedContent results = await _api.search(query, musicFolderId: folder);
      final List<SubsonicPlaylist> playlists = await _matchingPlaylists(query);
      if (isClosed) return;
      emit(state.copyWith(
        status: SearchStatus.done,
        results: results,
        playlists: playlists,
      ));
    } on ApiException catch (error) {
      emit(state.copyWith(status: SearchStatus.failed, errorMessage: error.message));
    }
  }

  /// Le BFF ne cherche pas dans les playlists : filtrage local sur leur nom.
  Future<List<SubsonicPlaylist>> _matchingPlaylists(String query) async {
    try {
      final List<SubsonicPlaylist> all = await _api.playlists();
      final String needle = query.toLowerCase();
      return all
          .where((SubsonicPlaylist p) => p.name.toLowerCase().contains(needle))
          .toList(growable: false);
    } on ApiException {
      return const <SubsonicPlaylist>[];
    }
  }

  void _onFilter(SearchFilterChanged event, Emitter<SearchState> emit) {
    emit(state.copyWith(filter: event.filter));
  }

  void _onCleared(SearchCleared event, Emitter<SearchState> emit) {
    emit(state.copyWith(
      query: '',
      status: SearchStatus.idle,
      results: MixedContent.empty,
      playlists: const <SubsonicPlaylist>[],
    ));
  }

  /// Neutralise l'échec d'une suggestion. La requête est passée en fonction pour
  /// que même une erreur levée avant le premier `await` soit interceptée.
  Future<T?> _guard<T>(Future<T> Function() request) async {
    try {
      return await request();
    } on ApiException {
      return null;
    }
  }
}
