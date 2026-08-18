import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../shared/api/api_client.dart';
import '../../../../shared/models/subsonic_album.dart';
import '../../../../shared/models/subsonic_artist.dart';
import '../../../../shared/models/subsonic_song.dart';

enum ArtistStatus { loading, ready, failed }

class ArtistState extends Equatable {
  const ArtistState({
    this.status = ArtistStatus.loading,
    this.artist,
    this.info,
    this.topSongs = const <SubsonicSong>[],
    this.songCount = 0,
    this.errorMessage,
  });

  final ArtistStatus status;
  final SubsonicArtist? artist;
  final ArtistInfo? info;
  final List<SubsonicSong> topSongs;
  final int songCount;
  final String? errorMessage;

  ArtistState copyWith({
    ArtistStatus? status,
    SubsonicArtist? artist,
    ArtistInfo? info,
    List<SubsonicSong>? topSongs,
    int? songCount,
    String? errorMessage,
  }) {
    return ArtistState(
      status: status ?? this.status,
      artist: artist ?? this.artist,
      info: info ?? this.info,
      topSongs: topSongs ?? this.topSongs,
      songCount: songCount ?? this.songCount,
      errorMessage: errorMessage,
    );
  }

  @override
  List<Object?> get props =>
      <Object?>[status, artist, info, topSongs, songCount, errorMessage];
}

/// Charge un artiste, sa biographie et un échantillon de titres.
///
/// L'API Subsonic n'expose pas de « titres populaires » : on agrège les premiers
/// titres des albums les plus récents, ce qui donne une liste représentative
/// sans multiplier les requêtes.
class ArtistCubit extends Cubit<ArtistState> {
  ArtistCubit({required ApiClient api, required this.artistId})
      : _api = api,
        super(const ArtistState());

  static const int albumsSampledForTopSongs = 4;
  static const int albumsSampledForShuffle = 20;
  static const int topSongsCount = 6;

  final ApiClient _api;
  final String artistId;

  Future<void> load() async {
    emit(const ArtistState(status: ArtistStatus.loading));
    try {
      final SubsonicArtist artist = await _api.artist(artistId);
      emit(ArtistState(
        status: ArtistStatus.ready,
        artist: artist,
        songCount: _knownSongCount(artist.albums),
      ));
      await Future.wait<void>(<Future<void>>[_loadInfo(), _loadTopSongs(artist)]);
    } on ApiException catch (error) {
      emit(ArtistState(status: ArtistStatus.failed, errorMessage: error.message));
    }
  }

  int _knownSongCount(List<SubsonicAlbum> albums) {
    return albums.fold<int>(0, (int sum, SubsonicAlbum a) => sum + (a.songCount ?? 0));
  }

  /// La biographie est un bonus : son absence ne doit pas être signalée.
  Future<void> _loadInfo() async {
    try {
      emit(state.copyWith(info: await _api.artistInfo(artistId)));
    } on ApiException {
      return;
    }
  }

  Future<void> _loadTopSongs(SubsonicArtist artist) async {
    final List<SubsonicSong> songs =
        await _fetchSongs(artist.albums.take(albumsSampledForTopSongs));
    if (isClosed) return;
    emit(state.copyWith(topSongs: songs.take(topSongsCount).toList(growable: false)));
  }

  /// Tous les titres de l'artiste, pour la lecture aléatoire.
  Future<List<SubsonicSong>> allSongs() async {
    final SubsonicArtist? artist = state.artist;
    if (artist == null) return const <SubsonicSong>[];
    return _fetchSongs(artist.albums.take(albumsSampledForShuffle));
  }

  Future<List<SubsonicSong>> _fetchSongs(Iterable<SubsonicAlbum> albums) async {
    final List<SubsonicAlbum?> details = await Future.wait<SubsonicAlbum?>(
      albums.map((SubsonicAlbum album) async {
        try {
          return await _api.album(album.id);
        } on ApiException {
          return null;
        }
      }),
    );
    return details
        .whereType<SubsonicAlbum>()
        .expand((SubsonicAlbum album) => album.songs)
        .toList(growable: false);
  }

  Future<void> toggleFavorite() async {
    final SubsonicArtist? artist = state.artist;
    if (artist == null) return;
    final bool next = !artist.starred;
    emit(state.copyWith(artist: artist.copyWith(starred: next)));
    try {
      await _api.setStarred(starred: next, artistId: artist.id);
    } on ApiException catch (error) {
      emit(state.copyWith(artist: artist.copyWith(starred: !next), errorMessage: error.message));
    }
  }
}
