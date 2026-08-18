import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../shared/api/api_client.dart';
import '../../../../shared/models/subsonic_playlist.dart';
import '../../../../shared/models/subsonic_song.dart';

enum PlaylistStatus { loading, ready, failed, deleted }

class PlaylistDetailState extends Equatable {
  const PlaylistDetailState({
    this.status = PlaylistStatus.loading,
    this.playlist,
    this.saving = false,
    this.errorMessage,
  });

  final PlaylistStatus status;
  final SubsonicPlaylist? playlist;
  final bool saving;
  final String? errorMessage;

  PlaylistDetailState copyWith({
    PlaylistStatus? status,
    SubsonicPlaylist? playlist,
    bool? saving,
    String? errorMessage,
  }) {
    return PlaylistDetailState(
      status: status ?? this.status,
      playlist: playlist ?? this.playlist,
      saving: saving ?? this.saving,
      errorMessage: errorMessage,
    );
  }

  @override
  List<Object?> get props => <Object?>[status, playlist, saving, errorMessage];
}

/// Détail d'une playlist : réordonnancement, retrait de titres, renommage.
class PlaylistDetailCubit extends Cubit<PlaylistDetailState> {
  PlaylistDetailCubit({required ApiClient api, required this.playlistId})
      : _api = api,
        super(const PlaylistDetailState());

  final ApiClient _api;
  final String playlistId;

  Future<void> load() async {
    emit(const PlaylistDetailState(status: PlaylistStatus.loading));
    try {
      emit(PlaylistDetailState(
        status: PlaylistStatus.ready,
        playlist: await _api.playlist(playlistId),
      ));
    } on ApiException catch (error) {
      emit(PlaylistDetailState(status: PlaylistStatus.failed, errorMessage: error.message));
    }
  }

  /// Déplace un titre. L'ordre local est appliqué immédiatement, puis la
  /// playlist est réécrite côté serveur (Subsonic ne sait pas déplacer une entrée).
  Future<void> move(int from, int to) async {
    final SubsonicPlaylist? playlist = state.playlist;
    if (playlist == null || from == to) return;
    final List<SubsonicSong> songs = <SubsonicSong>[...playlist.entries];
    if (from < 0 || from >= songs.length || to < 0 || to >= songs.length) return;
    final int previousCount = songs.length;
    songs.insert(to, songs.removeAt(from));
    emit(state.copyWith(playlist: _withEntries(playlist, songs), saving: true));
    await _persist(
      playlist,
      () => _api.reorderPlaylist(
        playlistId,
        songs.map((SubsonicSong s) => s.id).toList(growable: false),
        previousCount,
      ),
    );
  }

  Future<void> removeAt(int index) async {
    final SubsonicPlaylist? playlist = state.playlist;
    if (playlist == null) return;
    final List<SubsonicSong> songs = <SubsonicSong>[...playlist.entries];
    if (index < 0 || index >= songs.length) return;
    songs.removeAt(index);
    emit(state.copyWith(playlist: _withEntries(playlist, songs), saving: true));
    await _persist(
      playlist,
      () => _api.updatePlaylist(playlistId, songIndexesToRemove: <int>[index]),
    );
  }

  Future<void> rename(String name) async {
    final SubsonicPlaylist? playlist = state.playlist;
    if (playlist == null || name.trim().isEmpty) return;
    emit(state.copyWith(saving: true));
    try {
      await _api.updatePlaylist(playlistId, name: name.trim());
      await load();
    } on ApiException catch (error) {
      emit(state.copyWith(saving: false, errorMessage: error.message));
    }
  }

  Future<void> delete() async {
    emit(state.copyWith(saving: true));
    try {
      await _api.deletePlaylist(playlistId);
      emit(state.copyWith(status: PlaylistStatus.deleted, saving: false));
    } on ApiException catch (error) {
      emit(state.copyWith(saving: false, errorMessage: error.message));
    }
  }

  /// Applique l'écriture ; en cas d'échec, restaure l'état précédent.
  Future<void> _persist(SubsonicPlaylist previous, Future<void> Function() action) async {
    try {
      await action();
      if (isClosed) return;
      emit(state.copyWith(saving: false));
    } on ApiException catch (error) {
      if (isClosed) return;
      emit(state.copyWith(playlist: previous, saving: false, errorMessage: error.message));
    }
  }

  SubsonicPlaylist _withEntries(SubsonicPlaylist playlist, List<SubsonicSong> songs) {
    return SubsonicPlaylist(
      id: playlist.id,
      name: playlist.name,
      comment: playlist.comment,
      owner: playlist.owner,
      songCount: songs.length,
      duration: playlist.duration,
      coverArt: playlist.coverArt,
      changed: playlist.changed,
      entries: songs,
    );
  }
}
