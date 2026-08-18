import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../shared/api/api_client.dart';
import '../../../../shared/models/subsonic_album.dart';
import '../../data/home_repository.dart';

enum SectionStatus { initial, loading, ready, failed }

/// Une section de l'accueil échoue indépendamment des autres : un genre
/// indisponible ne doit pas vider les carrousels d'albums.
class HomeState extends Equatable {
  const HomeState({
    this.status = SectionStatus.initial,
    this.newest = const <SubsonicAlbum>[],
    this.recent = const <SubsonicAlbum>[],
    this.mixes = const <HomeMix>[],
    this.errorMessage,
  });

  final SectionStatus status;
  final List<SubsonicAlbum> newest;
  final List<SubsonicAlbum> recent;
  final List<HomeMix> mixes;
  final String? errorMessage;

  bool get isEmpty => newest.isEmpty && recent.isEmpty && mixes.isEmpty;

  HomeState copyWith({
    SectionStatus? status,
    List<SubsonicAlbum>? newest,
    List<SubsonicAlbum>? recent,
    List<HomeMix>? mixes,
    String? errorMessage,
  }) {
    return HomeState(
      status: status ?? this.status,
      newest: newest ?? this.newest,
      recent: recent ?? this.recent,
      mixes: mixes ?? this.mixes,
      errorMessage: errorMessage,
    );
  }

  @override
  List<Object?> get props => <Object?>[status, newest, recent, mixes, errorMessage];
}

class HomeCubit extends Cubit<HomeState> {
  HomeCubit(this._repository) : super(const HomeState());

  final HomeRepository _repository;

  /// Charge les trois sections en parallèle et ne signale une erreur globale que
  /// si tout a échoué.
  Future<void> load() async {
    emit(state.copyWith(status: SectionStatus.loading, errorMessage: null));
    final List<Object?> results = await Future.wait<Object?>(<Future<Object?>>[
      _guard(_repository.newestAlbums),
      _guard(_repository.recentlyPlayedAlbums),
      _guard(_repository.mixes),
    ]);
    final List<SubsonicAlbum>? newest = results[0] as List<SubsonicAlbum>?;
    final List<SubsonicAlbum>? recent = results[1] as List<SubsonicAlbum>?;
    final List<HomeMix>? mixes = results[2] as List<HomeMix>?;
    final bool allFailed = newest == null && recent == null && mixes == null;
    emit(HomeState(
      status: allFailed ? SectionStatus.failed : SectionStatus.ready,
      newest: newest ?? const <SubsonicAlbum>[],
      recent: recent ?? const <SubsonicAlbum>[],
      mixes: mixes ?? const <HomeMix>[],
      errorMessage: allFailed ? 'Serveur injoignable.' : null,
    ));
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
