import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../features/playlist/presentation/widgets/add_to_playlist_sheet.dart';
import '../../shared/api/api_client.dart';
import '../../shared/audio/playback_service.dart';
import '../../shared/models/subsonic_song.dart';
import '../di/injection.dart';
import 'cover_image.dart';

/// Menu contextuel d'un titre, partagé par l'album, la playlist et la recherche.
Future<void> showSongActions(BuildContext context, SubsonicSong song) {
  return showModalBottomSheet<void>(
    context: context,
    builder: (BuildContext sheetContext) => _SongActions(song: song),
  );
}

class _SongActions extends StatelessWidget {
  const _SongActions({required this.song});

  final SubsonicSong song;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _header(),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.playlist_play_rounded),
            title: const Text('Lire ensuite'),
            onTap: () => _pop(context, () => sl<PlaybackService>().playNext(song)),
          ),
          ListTile(
            leading: const Icon(Icons.queue_rounded),
            title: const Text('Ajouter à la file'),
            onTap: () => _pop(context, () => sl<PlaybackService>().enqueue(<SubsonicSong>[song])),
          ),
          ListTile(
            leading: Icon(song.starred ? Icons.favorite_rounded : Icons.favorite_border_rounded),
            title: Text(song.starred ? 'Retirer des favoris' : 'Ajouter aux favoris'),
            onTap: () => _pop(
              context,
              () => sl<ApiClient>().setStarred(starred: !song.starred, songId: song.id),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.playlist_add_rounded),
            title: const Text('Ajouter à une playlist'),
            onTap: () => _addToPlaylist(context),
          ),
          if (song.albumId != null)
            ListTile(
              leading: const Icon(Icons.album_rounded),
              title: const Text('Voir l’album'),
              onTap: () {
                Navigator.of(context).pop();
                context.push('/album/${song.albumId}');
              },
            ),
          if (song.artistId != null)
            ListTile(
              leading: const Icon(Icons.person_rounded),
              title: const Text('Voir l’artiste'),
              onTap: () {
                Navigator.of(context).pop();
                context.push('/artist/${song.artistId}');
              },
            ),
          ListTile(
            leading: const Icon(Icons.share_rounded),
            title: const Text('Partager'),
            onTap: () {
              Navigator.of(context).pop();
              SharePlus.instance
                  .share(ShareParams(text: '${song.artist ?? ''} — ${song.title}'));
            },
          ),
        ],
      ),
    );
  }

  Widget _header() {
    return ListTile(
      leading: SizedBox(
        width: 46,
        height: 46,
        child: CoverImage(artworkId: song.artworkId, size: 120, radius: 8),
      ),
      title: Text(song.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(song.artist ?? '', maxLines: 1, overflow: TextOverflow.ellipsis),
    );
  }

  /// Exécute l'action puis referme, en signalant toute erreur d'API.
  Future<void> _pop(BuildContext context, Future<void> Function() action) async {
    final NavigatorState navigator = Navigator.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    navigator.pop();
    try {
      await action();
    } on ApiException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  Future<void> _addToPlaylist(BuildContext context) async {
    final NavigatorState navigator = Navigator.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final BuildContext rootContext = navigator.context;
    navigator.pop();
    final String? playlistName = await AddToPlaylistSheet.show(
      rootContext,
      songIds: <String>[song.id],
      label: song.title,
    );
    if (playlistName != null) {
      messenger.showSnackBar(SnackBar(content: Text('Ajouté à « $playlistName ».')));
    }
  }
}
