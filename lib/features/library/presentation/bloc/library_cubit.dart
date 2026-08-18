import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../shared/api/api_client.dart';
import '../../../../shared/data/library_scope.dart';
import '../../../../shared/models/search_result.dart';
import '../../../../shared/models/subsonic_album.dart';
import '../../../../shared/models/subsonic_artist.dart';
import '../../../../shared/models/subsonic_playlist.dart';

/// Onglets de la bibliothèque (chips de la maquette).
enum LibraryTab { albums, artists, playlists, favorites }

enum LibraryStatus { initial, loading, ready, failed }

class LibraryState extends Equatable {
  const LibraryState({
    this.tab = LibraryTab.albums,
    this.status = LibraryStatus.initial,
    this.albums = const <SubsonicAlbum>[],
    this.hasMoreAlbums = true,
    this.loadingMore = false,
    this.artistIndex = const <ArtistIndexEntry>[],
    this.playlists = const <SubsonicPlaylist>[],
    this.favorites = MixedContent.empty,
    this.essentials = const <SubsonicAlbum>[],
    this.errorMessage,
  });

  final LibraryTab tab;
  final LibraryStatus status;
  final List<SubsonicAlbum> albums;
  final bool hasMoreAlbums;
  final bool loadingMore;
  final List<ArtistIndexEntry> artistIndex;
  final List<SubsonicPlaylist> playlists;
  final MixedContent favorites;
  final List<SubsonicAlbum> essentials;
  final String? errorMessage;

  int get artistCount =>
      artistIndex.fold<int>(0, (int sum, ArtistIndexEntry e) => sum + e.artists.length);

  /// Nombre d'albums connus ; suffixé « + » tant que la pagination n'est pas finie.
  String get albumCountLabel => hasMoreAlbums ? '${albums.length}+' : albums.length.toString();

  List<SubsonicArtist> get allArtists =>
      artistIndex.expand((ArtistIndexEntry e) => e.artists).toList(growable: false);

  LibraryState copyWith({
    LibraryTab? tab,
    LibraryStatus? status,
    List<SubsonicAlbum>? albums,
    bool? hasMoreAlbums,
    bool? loadingMore,
    List<ArtistIndexEntry>? artistIndex,
    List<SubsonicPlaylist>? playlists,
    MixedContent? favorites,
    List<SubsonicAlbum>? essentials,
    String? errorMessage,
  }) {
    return LibraryState(
      tab: tab ?? this.tab,
      status: status ?? this.status,
      albums: albums ?? this.albums,
      hasMoreAlbums: hasMoreAlbums ?? this.hasMoreAlbums,
      loadingMore: loadingMore ?? this.loadingMore,
      artistIndex: artistIndex ?? this.artistIndex,
      playlists: playlists ?? this.playlists,
      favorites: favorites ?? this.favorites,
      essentials: essentials ?? this.essentials,
      errorMessage: errorMessage,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        tab,
        status,
        albums,
        hasMoreAlbums,
        loadingMore,
        artistIndex,
        playlists,
        favorites,
        essentials,
        errorMessage,
      ];
}

class LibraryCubit extends Cubit<LibraryState> {
  LibraryCubit({required ApiClient api, required LibraryScope scope})
      : _api = api,
        _scope = scope,
        super(const LibraryState());

  static const int pageSize = 30;

  final ApiClient _api;
  final LibraryScope _scope;

  void selectTab(LibraryTab tab) => emit(state.copyWith(tab: tab));

  /// Charge toutes les sections ; seul un échec global remonte en erreur.
  Future<void> load() async {
    emit(state.copyWith(status: LibraryStatus.loading, errorMessage: null));
    final String? folder = await _scope.musicFolderId();
    final List<Object?> results = await Future.wait<Object?>(<Future<Object?>>[
      _guard(() =>
          _api.albums(type: 'alphabeticalByName', size: pageSize, musicFolderId: folder)),
      _guard(() => _api.artistIndex(musicFolderId: folder)),
      _guard(_api.playlists),
      _guard(() => _api.starred(musicFolderId: folder)),
      _guard(() => _api.albums(type: 'frequent', size: 12, musicFolderId: folder)),
    ]);
    if (isClosed) return;
    final List<SubsonicAlbum>? albums = results[0] as List<SubsonicAlbum>?;
    final bool allFailed = results.every((Object? r) => r == null);
    emit(state.copyWith(
      status: allFailed ? LibraryStatus.failed : LibraryStatus.ready,
      albums: albums ?? const <SubsonicAlbum>[],
      hasMoreAlbums: (albums?.length ?? 0) == pageSize,
      artistIndex: (results[1] as List<ArtistIndexEntry>?) ?? const <ArtistIndexEntry>[],
      playlists: (results[2] as List<SubsonicPlaylist>?) ?? const <SubsonicPlaylist>[],
      favorites: (results[3] as MixedContent?) ?? MixedContent.empty,
      essentials: (results[4] as List<SubsonicAlbum>?) ?? const <SubsonicAlbum>[],
      errorMessage: allFailed ? 'Serveur injoignable.' : null,
    ));
  }

  /// Page suivante des albums (défilement infini de l'onglet Albums).
  Future<void> loadMoreAlbums() async {
    if (state.loadingMore || !state.hasMoreAlbums) return;
    emit(state.copyWith(loadingMore: true));
    try {
      final List<SubsonicAlbum> page = await _api.albums(
        type: 'alphabeticalByName',
        size: pageSize,
        offset: state.albums.length,
        musicFolderId: await _scope.musicFolderId(),
      );
      if (isClosed) return;
      emit(state.copyWith(
        albums: <SubsonicAlbum>[...state.albums, ...page],
        hasMoreAlbums: page.length == pageSize,
        loadingMore: false,
      ));
    } on ApiException {
      if (isClosed) return;
      emit(state.copyWith(loadingMore: false, hasMoreAlbums: false));
    }
  }

  /// Rafraîchit les favoris seuls (retour depuis un détail où un ♥ a changé).
  Future<void> refreshFavorites() async {
    try {
      final MixedContent favorites =
          await _api.starred(musicFolderId: await _scope.musicFolderId());
      if (isClosed) return;
      emit(state.copyWith(favorites: favorites));
    } on ApiException {
      return;
    }
  }

  Future<void> refreshPlaylists() async {
    try {
      final List<SubsonicPlaylist> playlists = await _api.playlists();
      if (isClosed) return;
      emit(state.copyWith(playlists: playlists));
    } on ApiException {
      return;
    }
  }

  /// Neutralise l'échec d'une section. La requête est passée en fonction pour
  /// que même une erreur levée avant le premier `await` soit interceptée.
  Future<T?> _guard<T>(Future<T> Function() request) async {
    try {
      return await request();
    } on ApiException {
      return null;
    }
  }
}
