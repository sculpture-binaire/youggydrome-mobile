import 'package:equatable/equatable.dart';

import 'json_utils.dart';
import 'subsonic_song.dart';

/// Album Subsonic (`AlbumID3`). `songs` n'est peuplé que par `GET /albums/{id}`.
class SubsonicAlbum extends Equatable {
  const SubsonicAlbum({
    required this.id,
    required this.name,
    this.artist,
    this.artistId,
    this.coverArt,
    this.songCount,
    this.duration,
    this.year,
    this.genre,
    this.created,
    this.starred = false,
    this.songs = const <SubsonicSong>[],
  });

  factory SubsonicAlbum.fromJson(Map<String, dynamic> json) {
    return SubsonicAlbum(
      id: asRequiredString(json['id']),
      // `getAlbum` renvoie `name`, les objets Child renvoient `album` ou `title`.
      name: asString(json['name']) ??
          asString(json['album']) ??
          asString(json['title']) ??
          'Album inconnu',
      artist: asString(json['artist']),
      artistId: asString(json['artistId']),
      coverArt: asString(json['coverArt']),
      songCount: asInt(json['songCount']),
      duration: asInt(json['duration']),
      year: asInt(json['year']),
      genre: asString(json['genre']),
      created: asDateTime(json['created']),
      starred: asStarred(json['starred']),
      songs: SubsonicSong.listFrom(json['song']),
    );
  }

  static List<SubsonicAlbum> listFrom(dynamic value) {
    return asMapList(value).map(SubsonicAlbum.fromJson).toList(growable: false);
  }

  final String id;
  final String name;
  final String? artist;
  final String? artistId;
  final String? coverArt;
  final int? songCount;
  final int? duration;
  final int? year;
  final String? genre;
  final DateTime? created;
  final bool starred;
  final List<SubsonicSong> songs;

  String get artworkId => coverArt ?? id;

  SubsonicAlbum copyWith({bool? starred, List<SubsonicSong>? songs}) {
    return SubsonicAlbum(
      id: id,
      name: name,
      artist: artist,
      artistId: artistId,
      coverArt: coverArt,
      songCount: songCount,
      duration: duration,
      year: year,
      genre: genre,
      created: created,
      starred: starred ?? this.starred,
      songs: songs ?? this.songs,
    );
  }

  @override
  List<Object?> get props => <Object?>[id, name, artist, year, starred, songs.length];
}
