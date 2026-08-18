import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/gradient_button.dart';
import '../../../../core/widgets/media_cards.dart';
import '../../../../core/widgets/song_action_sheet.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../../shared/api/api_client.dart';
import '../../../../shared/audio/playback_service.dart';
import '../../../../shared/models/subsonic_album.dart';
import '../../../../shared/models/subsonic_song.dart';
import '../../../player/presentation/bloc/player_cubit.dart';
import '../../../player/presentation/widgets/play_collection_button.dart';
import '../../../player/presentation/widgets/player_dock.dart';
import '../../../playlist/presentation/widgets/add_to_playlist_sheet.dart';
import '../bloc/album_cubit.dart';
import '../widgets/vinyl_artwork.dart';

/// Détail d'un album (maquette avec pochette vinyle et liste de pistes).
class AlbumPage extends StatelessWidget {
  const AlbumPage({super.key, required this.albumId});

  final String albumId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider<AlbumCubit>(
      create: (BuildContext context) =>
          AlbumCubit(api: sl<ApiClient>(), albumId: albumId)..load(),
      child: const _AlbumView(),
    );
  }
}

class _AlbumView extends StatelessWidget {
  const _AlbumView();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      bottomNavigationBar: const PlayerDock(),
      body: BlocConsumer<AlbumCubit, AlbumState>(
        listenWhen: (AlbumState a, AlbumState b) =>
            b.errorMessage != null && b.status == AlbumStatus.ready,
        listener: (BuildContext context, AlbumState state) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(state.errorMessage!)));
        },
        builder: (BuildContext context, AlbumState state) {
          return switch (state.status) {
            AlbumStatus.loading => const _AlbumScaffold(child: LoadingView(height: 320)),
            AlbumStatus.failed => _AlbumScaffold(
                child: ErrorView(
                  message: state.errorMessage ?? 'Album introuvable.',
                  onRetry: context.read<AlbumCubit>().load,
                ),
              ),
            AlbumStatus.ready => _AlbumContent(album: state.album!),
          };
        },
      ),
    );
  }
}

class _AlbumScaffold extends StatelessWidget {
  const _AlbumScaffold({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        children: <Widget>[
          Align(
            alignment: Alignment.centerLeft,
            child: IconButton(
              onPressed: () => context.pop(),
              icon: const Icon(Icons.arrow_back_rounded),
            ),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }
}

class _AlbumContent extends StatelessWidget {
  const _AlbumContent({required this.album});

  final SubsonicAlbum album;

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      slivers: <Widget>[
        SliverAppBar(
          pinned: true,
          backgroundColor: AppColors.background,
          leading: IconButton(
            onPressed: () => context.pop(),
            icon: const Icon(Icons.arrow_back_rounded),
          ),
          actions: <Widget>[
            IconButton(
              onPressed: () => _showAlbumMenu(context),
              icon: const Icon(Icons.more_horiz_rounded),
            ),
          ],
        ),
        SliverToBoxAdapter(child: _Header(album: album)),
        SliverList.builder(
          itemCount: album.songs.length,
          itemBuilder: (BuildContext context, int index) => _SongRow(
            album: album,
            index: index,
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ],
    );
  }

  void _showAlbumMenu(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (BuildContext sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ListTile(
              leading: const Icon(Icons.queue_rounded),
              title: const Text('Ajouter à la file'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                sl<PlaybackService>().enqueue(album.songs);
              },
            ),
            ListTile(
              leading: const Icon(Icons.playlist_add_rounded),
              title: const Text('Ajouter à une playlist'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                AddToPlaylistSheet.show(
                  context,
                  songIds: album.songs.map((SubsonicSong s) => s.id).toList(growable: false),
                  label: album.name,
                );
              },
            ),
            if (album.artistId != null)
              ListTile(
                leading: const Icon(Icons.person_rounded),
                title: const Text('Voir l’artiste'),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  context.push('/artist/${album.artistId}');
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.album});

  final SubsonicAlbum album;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Center(child: VinylArtwork(artworkId: album.artworkId)),
          const SizedBox(height: 20),
          Text(
            album.name,
            style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w800, height: 1.15),
          ),
          const SizedBox(height: 3),
          InkWell(
            onTap: album.artistId == null ? null : () => context.push('/artist/${album.artistId}'),
            child: Text(
              album.artist ?? '',
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
              ).copyWith(color: AppColors.primaryOf(context)),
            ),
          ),
          if (album.year != null)
            Text(
              album.year.toString(),
              style: const TextStyle(color: AppColors.textMuted, fontSize: 14),
            ),
          const SizedBox(height: 16),
          _Actions(album: album),
          const SizedBox(height: 14),
          _MetaStrip(album: album),
          const SizedBox(height: 10),
        ],
      ),
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({required this.album});

  final SubsonicAlbum album;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: PlayCollectionButton(
            songIds: album.songs.map((SubsonicSong song) => song.id).toList(growable: false),
            onPlay: () => sl<PlaybackService>().playAlbum(album),
          ),
        ),
        const SizedBox(width: 10),
        GhostButton(
          width: 58,
          active: album.starred,
          onPressed: context.read<AlbumCubit>().toggleFavorite,
          child: Icon(
            album.starred ? Icons.favorite_rounded : Icons.favorite_border_rounded,
            color: album.starred ? AppColors.accent : AppColors.text,
          ),
        ),
        const SizedBox(width: 10),
        GhostButton(
          width: 58,
          onPressed: () => SharePlus.instance
              .share(ShareParams(text: '${album.artist ?? ''} — ${album.name}')),
          child: const Icon(Icons.share_rounded),
        ),
      ],
    );
  }
}

/// Bandeau genre / année / durée totale, comme dans la maquette.
class _MetaStrip extends StatelessWidget {
  const _MetaStrip({required this.album});

  final SubsonicAlbum album;

  @override
  Widget build(BuildContext context) {
    final List<Widget> items = <Widget>[
      if (album.genre != null) _item(Icons.music_note_rounded, album.genre!),
      if (album.year != null) _item(Icons.calendar_today_rounded, album.year.toString()),
      _item(Icons.schedule_rounded, formatSeconds(album.duration)),
      _item(Icons.queue_music_rounded, pluralize(album.songs.length, 'titre')),
    ];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Wrap(spacing: 18, runSpacing: 8, children: items),
    );
  }

  Widget _item(IconData icon, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(icon, size: 15, color: AppColors.textMuted),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(color: AppColors.textMuted, fontSize: 13)),
      ],
    );
  }
}

class _SongRow extends StatelessWidget {
  const _SongRow({required this.album, required this.index});

  final SubsonicAlbum album;
  final int index;

  @override
  Widget build(BuildContext context) {
    final SubsonicSong song = album.songs[index];
    final String? currentSongId = context.select<PlayerCubit, String?>(
      (PlayerCubit cubit) => cubit.state.currentSongId,
    );
    final bool playing = currentSongId == song.id;
    return SongTile(
      song: song,
      playing: playing,
      leading: playing
          ? Icon(Icons.graphic_eq_rounded, size: 17, color: AppColors.primaryOf(context))
          : Text(
              (song.track ?? index + 1).toString(),
              style: const TextStyle(color: AppColors.textMuted, fontSize: 13.5),
            ),
      trailing: IconButton(
        onPressed: () => showSongActions(context, song),
        icon: const Icon(Icons.more_vert_rounded, size: 18, color: AppColors.textMuted),
      ),
      onTap: () => sl<PlaybackService>().playAlbum(album, startIndex: index),
    );
  }
}
