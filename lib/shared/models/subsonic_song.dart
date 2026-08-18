import 'package:equatable/equatable.dart';

import 'json_utils.dart';

/// Titre Subsonic (`Child`). Sert aussi d'entrée de playlist et de file d'attente.
class SubsonicSong extends Equatable {
  const SubsonicSong({
    required this.id,
    required this.title,
    this.artist,
    this.artistId,
    this.album,
    this.albumId,
    this.coverArt,
    this.duration,
    this.track,
    this.discNumber,
    this.year,
    this.genre,
    this.suffix,
    this.contentType,
    this.bitRate,
    this.starred = false,
  });

  factory SubsonicSong.fromJson(Map<String, dynamic> json) {
    return SubsonicSong(
      id: asRequiredString(json['id']),
      title: asString(json['title']) ?? asString(json['name']) ?? 'Titre inconnu',
      artist: asString(json['artist']),
      artistId: asString(json['artistId']),
      album: asString(json['album']),
      albumId: asString(json['albumId']),
      coverArt: asString(json['coverArt']),
      duration: asInt(json['duration']),
      track: asInt(json['track']),
      discNumber: asInt(json['discNumber']),
      year: asInt(json['year']),
      genre: asString(json['genre']),
      suffix: asString(json['suffix']),
      contentType: asString(json['contentType']),
      bitRate: asInt(json['bitRate']),
      starred: asStarred(json['starred']),
    );
  }

  static List<SubsonicSong> listFrom(dynamic value) {
    return asMapList(value).map(SubsonicSong.fromJson).toList(growable: false);
  }

  final String id;
  final String title;
  final String? artist;
  final String? artistId;
  final String? album;
  final String? albumId;
  final String? coverArt;
  final int? duration;
  final int? track;
  final int? discNumber;
  final int? year;
  final String? genre;
  final String? suffix;
  final String? contentType;
  final int? bitRate;
  final bool starred;

  /// Identifiant de pochette exploitable : Subsonic tolère l'id du titre en secours.
  String get artworkId => coverArt ?? albumId ?? id;

  SubsonicSong copyWith({bool? starred}) {
    return SubsonicSong(
      id: id,
      title: title,
      artist: artist,
      artistId: artistId,
      album: album,
      albumId: albumId,
      coverArt: coverArt,
      duration: duration,
      track: track,
      discNumber: discNumber,
      year: year,
      genre: genre,
      suffix: suffix,
      contentType: contentType,
      bitRate: bitRate,
      starred: starred ?? this.starred,
    );
  }

  @override
  List<Object?> get props => <Object?>[id, title, artist, album, duration, starred];
}
