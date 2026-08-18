import 'package:equatable/equatable.dart';

import 'json_utils.dart';
import 'subsonic_album.dart';
import 'subsonic_artist.dart';
import 'subsonic_song.dart';

/// Résultat de `GET /search` (`searchResult3`) et de `GET /starred` (`starred2`) :
/// les deux endpoints partagent la même forme (trois listes optionnelles).
class MixedContent extends Equatable {
  const MixedContent({
    this.artists = const <SubsonicArtist>[],
    this.albums = const <SubsonicAlbum>[],
    this.songs = const <SubsonicSong>[],
  });

  factory MixedContent.fromJson(Map<String, dynamic> json) {
    return MixedContent(
      artists: SubsonicArtist.listFrom(json['artist']),
      albums: SubsonicAlbum.listFrom(json['album']),
      songs: SubsonicSong.listFrom(json['song']),
    );
  }

  static const MixedContent empty = MixedContent();

  final List<SubsonicArtist> artists;
  final List<SubsonicAlbum> albums;
  final List<SubsonicSong> songs;

  bool get isEmpty => artists.isEmpty && albums.isEmpty && songs.isEmpty;
  int get total => artists.length + albums.length + songs.length;

  @override
  List<Object?> get props => <Object?>[artists, albums, songs];
}

/// Genre renvoyé par `GET /genres`.
class SubsonicGenre extends Equatable {
  const SubsonicGenre({required this.value, this.songCount = 0, this.albumCount = 0});

  factory SubsonicGenre.fromJson(Map<String, dynamic> json) {
    return SubsonicGenre(
      value: asRequiredString(json['value']),
      songCount: asInt(json['songCount']) ?? 0,
      albumCount: asInt(json['albumCount']) ?? 0,
    );
  }

  static List<SubsonicGenre> listFrom(dynamic value) {
    return asMapList(value)
        .map(SubsonicGenre.fromJson)
        .where((SubsonicGenre g) => g.value.isNotEmpty)
        .toList(growable: false);
  }

  final String value;
  final int songCount;
  final int albumCount;

  @override
  List<Object?> get props => <Object?>[value, songCount, albumCount];
}

/// Dossier de bibliothèque renvoyé par `GET /musicfolders`.
class MusicFolder extends Equatable {
  const MusicFolder({required this.id, required this.name});

  factory MusicFolder.fromJson(Map<String, dynamic> json) {
    return MusicFolder(
      id: asRequiredString(json['id']),
      name: asString(json['name']) ?? '',
    );
  }

  static List<MusicFolder> listFrom(dynamic value) {
    return asMapList(value).map(MusicFolder.fromJson).toList(growable: false);
  }

  final String id;
  final String name;

  /// Les livres audio vivent dans une seconde bibliothèque Navidrome ; on les
  /// exclut des vues musicales en filtrant sur le nom du dossier.
  bool get isAudiobookLibrary =>
      RegExp('livre|audiobook|audio.?book', caseSensitive: false).hasMatch(name);

  @override
  List<Object?> get props => <Object?>[id, name];
}

/// File d'attente serveur (`GET /queue`), partagée avec le client web.
class RemoteQueue extends Equatable {
  const RemoteQueue({
    this.songs = const <SubsonicSong>[],
    this.currentId,
    this.positionMs = 0,
  });

  factory RemoteQueue.fromJson(Map<String, dynamic> json) {
    return RemoteQueue(
      songs: SubsonicSong.listFrom(json['entry']),
      currentId: asString(json['current']),
      positionMs: asInt(json['position']) ?? 0,
    );
  }

  static const RemoteQueue empty = RemoteQueue();

  final List<SubsonicSong> songs;
  final String? currentId;
  final int positionMs;

  bool get isEmpty => songs.isEmpty;

  /// Index de reprise ; 0 si le serveur ne connaît pas la piste courante.
  int get currentIndex {
    if (currentId == null) return 0;
    final int index = songs.indexWhere((SubsonicSong s) => s.id == currentId);
    return index < 0 ? 0 : index;
  }

  @override
  List<Object?> get props => <Object?>[songs, currentId, positionMs];
}
