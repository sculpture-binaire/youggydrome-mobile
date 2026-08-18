import 'package:equatable/equatable.dart';

import '../../../shared/api/api_client.dart';
import '../../../shared/data/library_scope.dart';
import '../../../shared/models/search_result.dart';
import '../../../shared/models/subsonic_album.dart';
import '../../../shared/models/subsonic_song.dart';

/// Carte « Vos mixes » : soit un tirage aléatoire, soit un genre de la bibliothèque.
class HomeMix extends Equatable {
  const HomeMix({
    required this.label,
    required this.subtitle,
    required this.gradientIndex,
    this.genre,
  });

  final String label;
  final String subtitle;
  final int gradientIndex;

  /// `null` pour le mix découverte (titres aléatoires toutes catégories).
  final String? genre;

  @override
  List<Object?> get props => <Object?>[label, subtitle, gradientIndex, genre];
}

/// Compose l'accueil à partir des listes Subsonic disponibles.
class HomeRepository {
  HomeRepository({required ApiClient api, required LibraryScope scope})
      : _api = api,
        _scope = scope;

  static const int carouselSize = 15;
  static const int mixCount = 5;

  final ApiClient _api;
  final LibraryScope _scope;

  Future<List<SubsonicAlbum>> newestAlbums() async {
    return _api.albums(
      type: 'newest',
      size: carouselSize,
      musicFolderId: await _scope.musicFolderId(),
    );
  }

  /// « Écouté récemment » : Navidrome ordonne `recent` par dernière lecture.
  Future<List<SubsonicAlbum>> recentlyPlayedAlbums() async {
    return _api.albums(
      type: 'recent',
      size: carouselSize,
      musicFolderId: await _scope.musicFolderId(),
    );
  }

  /// Un mix découverte, puis un mix par genre le mieux fourni de la bibliothèque.
  Future<List<HomeMix>> mixes() async {
    final List<HomeMix> mixes = <HomeMix>[
      const HomeMix(
        label: 'Mix Découverte',
        subtitle: 'Inspiré de votre bibliothèque',
        gradientIndex: 0,
      ),
    ];
    final List<SubsonicGenre> genres = await _api.genres();
    final List<SubsonicGenre> sorted = <SubsonicGenre>[...genres]
      ..sort((SubsonicGenre a, SubsonicGenre b) => b.songCount.compareTo(a.songCount));
    for (final SubsonicGenre genre in sorted.take(mixCount - 1)) {
      mixes.add(HomeMix(
        label: 'Mix ${genre.value}',
        subtitle: pluralizeSongs(genre.songCount),
        gradientIndex: mixes.length,
        genre: genre.value,
      ));
    }
    return mixes;
  }

  static String pluralizeSongs(int count) => count > 1 ? '$count titres' : '$count titre';

  /// Titres à jouer pour un mix donné.
  Future<List<SubsonicSong>> loadMix(HomeMix mix) async {
    final String? folder = await _scope.musicFolderId();
    if (mix.genre == null) {
      return _api.randomSongs(size: 60, musicFolderId: folder);
    }
    final List<SubsonicSong> songs =
        await _api.songsByGenre(mix.genre!, count: 60, musicFolderId: folder);
    return <SubsonicSong>[...songs]..shuffle();
  }
}
