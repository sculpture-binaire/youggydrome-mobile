import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../shared/api/api_client.dart';
import '../../../../shared/models/subsonic_album.dart';

enum AlbumStatus { loading, ready, failed }

class AlbumState extends Equatable {
  const AlbumState({this.status = AlbumStatus.loading, this.album, this.errorMessage});

  final AlbumStatus status;
  final SubsonicAlbum? album;
  final String? errorMessage;

  @override
  List<Object?> get props => <Object?>[status, album, errorMessage];
}

class AlbumCubit extends Cubit<AlbumState> {
  AlbumCubit({required ApiClient api, required this.albumId})
      : _api = api,
        super(const AlbumState());

  final ApiClient _api;
  final String albumId;

  Future<void> load() async {
    emit(const AlbumState(status: AlbumStatus.loading));
    try {
      emit(AlbumState(status: AlbumStatus.ready, album: await _api.album(albumId)));
    } on ApiException catch (error) {
      emit(AlbumState(status: AlbumStatus.failed, errorMessage: error.message));
    }
  }

  /// Bascule le favori de façon optimiste, avec retour arrière si l'API refuse.
  Future<void> toggleFavorite() async {
    final SubsonicAlbum? album = state.album;
    if (album == null) return;
    final bool next = !album.starred;
    emit(AlbumState(status: AlbumStatus.ready, album: album.copyWith(starred: next)));
    try {
      await _api.setStarred(starred: next, albumId: album.id);
    } on ApiException catch (error) {
      emit(AlbumState(
        status: AlbumStatus.ready,
        album: album.copyWith(starred: !next),
        errorMessage: error.message,
      ));
    }
  }
}
