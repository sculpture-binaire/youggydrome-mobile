import 'package:equatable/equatable.dart';

import 'json_utils.dart';
import 'subsonic_song.dart';

/// Playlist Subsonic. Attention : les titres arrivent dans `entry`, jamais `song`.
class SubsonicPlaylist extends Equatable {
  const SubsonicPlaylist({
    required this.id,
    required this.name,
    this.comment,
    this.owner,
    this.songCount,
    this.duration,
    this.coverArt,
    this.changed,
    this.entries = const <SubsonicSong>[],
  });

  factory SubsonicPlaylist.fromJson(Map<String, dynamic> json) {
    return SubsonicPlaylist(
      id: asRequiredString(json['id']),
      name: asString(json['name']) ?? 'Playlist',
      comment: asString(json['comment']),
      owner: asString(json['owner']),
      songCount: asInt(json['songCount']),
      duration: asInt(json['duration']),
      coverArt: asString(json['coverArt']),
      changed: asDateTime(json['changed']),
      entries: SubsonicSong.listFrom(json['entry']),
    );
  }

  static List<SubsonicPlaylist> listFrom(dynamic value) {
    return asMapList(value).map(SubsonicPlaylist.fromJson).toList(growable: false);
  }

  final String id;
  final String name;
  final String? comment;
  final String? owner;
  final int? songCount;
  final int? duration;
  final String? coverArt;
  final DateTime? changed;
  final List<SubsonicSong> entries;

  /// Nombre de titres affichable même quand le détail n'est pas chargé.
  int get trackCount => entries.isNotEmpty ? entries.length : (songCount ?? 0);

  /// Jusqu'à 4 pochettes distinctes pour la mosaïque du détail playlist.
  List<String> get mosaicArtworkIds {
    final List<String> ids = <String>[];
    for (final SubsonicSong song in entries) {
      final String id = song.artworkId;
      if (!ids.contains(id)) ids.add(id);
      if (ids.length == 4) break;
    }
    return ids;
  }

  @override
  List<Object?> get props => <Object?>[id, name, songCount, entries.length, changed];
}
