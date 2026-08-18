import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/gradient_button.dart';
import '../../../../core/widgets/media_cards.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../../shared/api/api_client.dart';
import '../../../../shared/audio/playback_service.dart';
import '../../../../shared/models/subsonic_playlist.dart';
import '../../../../shared/models/subsonic_song.dart';
import '../../../player/presentation/bloc/player_cubit.dart';
import '../../../player/presentation/widgets/play_collection_button.dart';
import '../../../player/presentation/widgets/player_dock.dart';
import '../bloc/playlist_detail_cubit.dart';

/// Détail d'une playlist : mosaïque, actions et liste réordonnable.
class PlaylistPage extends StatelessWidget {
  const PlaylistPage({super.key, required this.playlistId});

  final String playlistId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider<PlaylistDetailCubit>(
      create: (BuildContext context) =>
          PlaylistDetailCubit(api: sl<ApiClient>(), playlistId: playlistId)..load(),
      child: const _PlaylistView(),
    );
  }
}

class _PlaylistView extends StatelessWidget {
  const _PlaylistView();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      bottomNavigationBar: const PlayerDock(),
      body: BlocConsumer<PlaylistDetailCubit, PlaylistDetailState>(
        listenWhen: (PlaylistDetailState a, PlaylistDetailState b) =>
            b.errorMessage != null || b.status == PlaylistStatus.deleted,
        listener: (BuildContext context, PlaylistDetailState state) {
          if (state.status == PlaylistStatus.deleted) {
            context.pop();
            return;
          }
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(state.errorMessage!)));
        },
        builder: (BuildContext context, PlaylistDetailState state) {
          if (state.status == PlaylistStatus.loading) {
            return const SafeArea(child: LoadingView(height: 320));
          }
          if (state.playlist == null) {
            return SafeArea(
              child: ErrorView(
                message: state.errorMessage ?? 'Playlist introuvable.',
                onRetry: context.read<PlaylistDetailCubit>().load,
              ),
            );
          }
          return _PlaylistContent(state: state);
        },
      ),
    );
  }
}

class _PlaylistContent extends StatelessWidget {
  const _PlaylistContent({required this.state});

  final PlaylistDetailState state;

  @override
  Widget build(BuildContext context) {
    final SubsonicPlaylist playlist = state.playlist!;
    return CustomScrollView(
      slivers: <Widget>[
        SliverAppBar(
          pinned: true,
          backgroundColor: AppColors.background,
          title: const Text('Ma playlist', style: TextStyle(fontSize: 16)),
          centerTitle: true,
          leading: IconButton(
            onPressed: () => context.pop(),
            icon: const Icon(Icons.arrow_back_rounded),
          ),
          actions: <Widget>[
            if (state.saving)
              Padding(
                padding: const EdgeInsets.only(right: 16),
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primaryOf(context)),
                ),
              )
            else
              IconButton(
                onPressed: () => _showMenu(context, playlist),
                icon: const Icon(Icons.more_horiz_rounded),
              ),
          ],
        ),
        SliverToBoxAdapter(child: _Header(playlist: playlist)),
        SliverReorderableList(
          itemCount: playlist.entries.length,
          onReorder: (int from, int to) => context
              .read<PlaylistDetailCubit>()
              .move(from, to > from ? to - 1 : to),
          itemBuilder: (BuildContext context, int index) => _SongRow(
            key: ValueKey<String>('${playlist.entries[index].id}#$index'),
            playlist: playlist,
            index: index,
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 28)),
      ],
    );
  }

  void _showMenu(BuildContext context, SubsonicPlaylist playlist) {
    final PlaylistDetailCubit cubit = context.read<PlaylistDetailCubit>();
    showModalBottomSheet<void>(
      context: context,
      builder: (BuildContext sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ListTile(
              leading: const Icon(Icons.drive_file_rename_outline_rounded),
              title: const Text('Renommer'),
              onTap: () async {
                Navigator.of(sheetContext).pop();
                final String? name = await _promptName(context, playlist.name);
                if (name != null) await cubit.rename(name);
              },
            ),
            ListTile(
              leading: const Icon(Icons.queue_rounded),
              title: const Text('Ajouter à la file'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                sl<PlaybackService>().enqueue(playlist.entries);
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline_rounded, color: AppColors.danger),
              title: const Text('Supprimer la playlist',
                  style: TextStyle(color: AppColors.danger)),
              onTap: () async {
                Navigator.of(sheetContext).pop();
                if (await _confirmDelete(context)) await cubit.delete();
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<String?> _promptName(BuildContext context, String current) {
    final TextEditingController controller = TextEditingController(text: current);
    return showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text('Renommer la playlist'),
        content: TextField(controller: controller, autofocus: true),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(controller.text),
            child: const Text('Enregistrer'),
          ),
        ],
      ),
    );
  }

  Future<bool> _confirmDelete(BuildContext context) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text('Supprimer la playlist ?'),
        content: const Text('Cette action est définitive.'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.playlist});

  final SubsonicPlaylist playlist;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              SizedBox(
                width: 132,
                height: 132,
                child: PlaylistMosaic(playlist: playlist, radius: 14),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      playlist.name,
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        height: 1.15,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.primaryOf(context).withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        pluralize(playlist.trackCount, 'titre'),
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ).copyWith(color: AppColors.primaryOf(context)),
                      ),
                    ),
                    if (playlist.comment != null) ...<Widget>[
                      const SizedBox(height: 8),
                      Text(
                        playlist.comment!,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: <Widget>[
              Expanded(
                child: PlayCollectionButton(
                  label: 'Lire',
                  songIds:
                      playlist.entries.map((SubsonicSong song) => song.id).toList(growable: false),
                  onPlay: () => sl<PlaybackService>().playPlaylist(playlist),
                ),
              ),
              const SizedBox(width: 10),
              GhostButton(
                width: 58,
                onPressed: playlist.entries.isEmpty
                    ? null
                    : () => sl<PlaybackService>().shuffleSongs(playlist.entries),
                child: const Icon(Icons.shuffle_rounded),
              ),
            ],
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

class _SongRow extends StatelessWidget {
  const _SongRow({super.key, required this.playlist, required this.index});

  final SubsonicPlaylist playlist;
  final int index;

  @override
  Widget build(BuildContext context) {
    final SubsonicSong song = playlist.entries[index];
    final String? currentSongId = context.select<PlayerCubit, String?>(
      (PlayerCubit cubit) => cubit.state.currentSongId,
    );
    return Material(
      color: AppColors.background,
      child: SongTile(
        song: song,
        showArtwork: true,
        playing: currentSongId == song.id,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            IconButton(
              onPressed: () => context.read<PlaylistDetailCubit>().removeAt(index),
              icon: const Icon(Icons.close_rounded, size: 18, color: AppColors.textMuted),
              tooltip: 'Retirer de la playlist',
            ),
            ReorderableDragStartListener(
              index: index,
              child: const Padding(
                padding: EdgeInsets.only(right: 6),
                child: Icon(Icons.drag_handle_rounded, color: AppColors.textFaint),
              ),
            ),
          ],
        ),
        onTap: () => sl<PlaybackService>().playPlaylist(playlist, startIndex: index),
      ),
    );
  }
}
