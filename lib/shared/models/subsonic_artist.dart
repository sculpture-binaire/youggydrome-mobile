import 'package:equatable/equatable.dart';

import 'json_utils.dart';
import 'subsonic_album.dart';

/// Artiste Subsonic (`ArtistID3`). `albums` n'est peuplé que par `GET /artists/{id}`.
class SubsonicArtist extends Equatable {
  const SubsonicArtist({
    required this.id,
    required this.name,
    this.coverArt,
    this.albumCount,
    this.artistImageUrl,
    this.starred = false,
    this.albums = const <SubsonicAlbum>[],
  });

  factory SubsonicArtist.fromJson(Map<String, dynamic> json) {
    return SubsonicArtist(
      id: asRequiredString(json['id']),
      name: asString(json['name']) ?? asString(json['artist']) ?? 'Artiste inconnu',
      coverArt: asString(json['coverArt']),
      albumCount: asInt(json['albumCount']),
      artistImageUrl: asString(json['artistImageUrl']),
      starred: asStarred(json['starred']),
      albums: SubsonicAlbum.listFrom(json['album']),
    );
  }

  static List<SubsonicArtist> listFrom(dynamic value) {
    return asMapList(value).map(SubsonicArtist.fromJson).toList(growable: false);
  }

  final String id;
  final String name;
  final String? coverArt;
  final int? albumCount;
  final String? artistImageUrl;
  final bool starred;
  final List<SubsonicAlbum> albums;

  String get artworkId => coverArt ?? id;

  SubsonicArtist copyWith({bool? starred}) {
    return SubsonicArtist(
      id: id,
      name: name,
      coverArt: coverArt,
      albumCount: albumCount,
      artistImageUrl: artistImageUrl,
      starred: starred ?? this.starred,
      albums: albums,
    );
  }

  @override
  List<Object?> get props => <Object?>[id, name, albumCount, starred, albums.length];
}

/// Complément de `GET /artists/{id}/info` (biographie et visuels).
class ArtistInfo extends Equatable {
  const ArtistInfo({this.biography, this.largeImageUrl, this.similarArtists = const <String>[]});

  factory ArtistInfo.fromJson(Map<String, dynamic> json) {
    return ArtistInfo(
      biography: _stripLinks(asString(json['biography'])),
      largeImageUrl: asString(json['largeImageUrl']) ?? asString(json['mediumImageUrl']),
      similarArtists: asMapList(json['similarArtist'])
          .map((Map<String, dynamic> e) => asRequiredString(e['name']))
          .where((String name) => name.isNotEmpty)
          .toList(growable: false),
    );
  }

  /// Les bios Last.fm relayées par Navidrome contiennent du HTML `<a href…>`.
  static String? _stripLinks(String? raw) {
    if (raw == null) return null;
    final String text = raw.replaceAll(RegExp('<[^>]*>'), '').trim();
    return text.isEmpty ? null : text;
  }

  final String? biography;
  final String? largeImageUrl;
  final List<String> similarArtists;

  @override
  List<Object?> get props => <Object?>[biography, largeImageUrl, similarArtists];
}

/// Une lettre de l'index alphabétique renvoyé par `GET /artists`.
class ArtistIndexEntry extends Equatable {
  const ArtistIndexEntry({required this.letter, required this.artists});

  final String letter;
  final List<SubsonicArtist> artists;

  /// Parse `{ "index": [ { "name": "A", "artist": [...] } ] }`.
  static List<ArtistIndexEntry> listFrom(dynamic indexValue) {
    return asMapList(indexValue)
        .map((Map<String, dynamic> e) => ArtistIndexEntry(
              letter: asRequiredString(e['name'], fallback: '#'),
              artists: SubsonicArtist.listFrom(e['artist']),
            ))
        .where((ArtistIndexEntry e) => e.artists.isNotEmpty)
        .toList(growable: false);
  }

  @override
  List<Object?> get props => <Object?>[letter, artists];
}
