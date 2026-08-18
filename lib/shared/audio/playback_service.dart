import 'package:audio_service/audio_service.dart';

import '../api/api_client.dart';
import '../models/subsonic_album.dart';
import '../models/subsonic_playlist.dart';
import '../models/subsonic_song.dart';
import 'youggy_audio_handler.dart';

/// Façade métier de la lecture : l'interface ne manipule jamais just_audio
/// directement, elle passe toujours par ce service.
class PlaybackService {
  PlaybackService({required YouggyAudioHandler handler, required ApiClient api})
      : _handler = handler,
        _api = api;

  final YouggyAudioHandler _handler;
  final ApiClient _api;

  YouggyAudioHandler get handler => _handler;

  /// Convertit un titre Subsonic en élément de file lisible par audio_service.
  /// L'`id` du MediaItem est l'URL de flux (exigence de just_audio) ; l'id
  /// Subsonic voyage dans `extras` pour le scrobble et la sauvegarde de file.
  MediaItem toMediaItem(SubsonicSong song) {
    return MediaItem(
      id: _api.streamUrl(song.id),
      title: song.title,
      artist: song.artist ?? 'Artiste inconnu',
      album: song.album,
      duration: song.duration == null ? null : Duration(seconds: song.duration!),
      artUri: Uri.parse(_api.coverArtUrl(song.artworkId, size: 600)),
      extras: <String, dynamic>{
        'songId': song.id,
        'albumId': song.albumId,
        'artistId': song.artistId,
        'artworkId': song.artworkId,
        'starred': song.starred,
      },
    );
  }

  Future<void> playSongs(List<SubsonicSong> songs, {int startIndex = 0}) {
    if (songs.isEmpty) return Future<void>.value();
    return _handler.loadQueue(
      songs.map(toMediaItem).toList(growable: false),
      startIndex: startIndex,
    );
  }

  Future<void> playAlbum(SubsonicAlbum album, {int startIndex = 0}) {
    return playSongs(album.songs, startIndex: startIndex);
  }

  Future<void> playPlaylist(SubsonicPlaylist playlist, {int startIndex = 0}) {
    return playSongs(playlist.entries, startIndex: startIndex);
  }

  /// Lecture aléatoire d'un ensemble de titres (bouton « Aléatoire »).
  Future<void> shuffleSongs(List<SubsonicSong> songs) async {
    if (songs.isEmpty) return;
    final List<SubsonicSong> shuffled = <SubsonicSong>[...songs]..shuffle();
    await playSongs(shuffled);
  }

  Future<void> enqueue(List<SubsonicSong> songs) {
    return _handler.addQueueItems(songs.map(toMediaItem).toList(growable: false));
  }

  Future<void> playNext(SubsonicSong song) => _handler.playNext(toMediaItem(song));

  /// Restaure une file sans lancer la lecture (reprise au démarrage de l'app).
  Future<void> restoreQueue(
    List<SubsonicSong> songs, {
    required int startIndex,
    required Duration position,
  }) {
    return _handler.loadQueue(
      songs.map(toMediaItem).toList(growable: false),
      startIndex: startIndex,
      position: position,
      autoPlay: false,
    );
  }

  /// Identifiants Subsonic de la file courante, dans l'ordre.
  List<String> get queueSongIds {
    return _handler.queue.value
        .map((MediaItem item) => item.extras?['songId'] as String?)
        .whereType<String>()
        .toList(growable: false);
  }

  String? get currentSongId => _handler.mediaItem.value?.extras?['songId'] as String?;
}
