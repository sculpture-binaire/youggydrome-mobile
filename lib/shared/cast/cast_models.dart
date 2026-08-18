import 'package:equatable/equatable.dart';

/// Etat global de la sortie Cast.
enum CastConnection { unavailable, available, connected }

/// Appareil Cast decouvert sur le reseau (issu d'androidx MediaRouter).
class CastDevice extends Equatable {
  const CastDevice({required this.id, required this.name, this.description = ''});

  final String id;
  final String name;
  final String description;

  @override
  List<Object?> get props => <Object?>[id, name, description];
}

/// Piste a envoyer au recepteur : URL absolue MP3 + metadonnees.
class CastTrack {
  const CastTrack({
    required this.songId,
    required this.url,
    required this.title,
    required this.artist,
    required this.album,
    required this.imageUrl,
    this.contentType = 'audio/mpeg',
    this.isLive = false,
  });

  final String songId;
  final String url;
  final String title;
  final String artist;
  final String album;
  final String imageUrl;
  final String contentType;
  final bool isLive;

  Map<String, dynamic> toMap() => <String, dynamic>{
        'songId': songId,
        'url': url,
        'title': title,
        'artist': artist,
        'album': album,
        'imageUrl': imageUrl,
        'contentType': contentType,
        'isLive': isLive,
      };
}