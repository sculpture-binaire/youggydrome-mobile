import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/cover_image.dart';
import '../../../../core/widgets/state_views.dart';
import '../bloc/player_cubit.dart';
import '../widgets/player_dock.dart';

/// File d'attente réordonnable (maquette « File d'attente » + bouton Vider).
class QueuePage extends StatelessWidget {
  const QueuePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('File d’attente', style: TextStyle(fontWeight: FontWeight.w700)),
        actions: <Widget>[
          BlocBuilder<PlayerCubit, PlayerState>(
            buildWhen: (PlayerState a, PlayerState b) => a.queue.length != b.queue.length,
            builder: (BuildContext context, PlayerState state) {
              if (state.queue.isEmpty) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: TextButton.icon(
                  onPressed: () => _confirmClear(context),
                  icon: const Icon(Icons.delete_sweep_rounded, size: 18),
                  label: const Text('Vider'),
                  style: TextButton.styleFrom(foregroundColor: AppColors.danger),
                ),
              );
            },
          ),
        ],
      ),
      bottomNavigationBar: const PlayerDock(),
      body: BlocBuilder<PlayerCubit, PlayerState>(
        builder: (BuildContext context, PlayerState state) {
          if (state.queue.isEmpty) {
            return const EmptyView(
              message: 'La file d’attente est vide.\nLance un album ou une playlist.',
              icon: Icons.queue_music_rounded,
            );
          }
          return _QueueList(state: state);
        },
      ),
    );
  }

  Future<void> _confirmClear(BuildContext context) async {
    final PlayerCubit cubit = context.read<PlayerCubit>();
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text('Vider la file ?'),
        content: const Text('La lecture en cours sera arrêtée.'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: const Text('Vider'),
          ),
        ],
      ),
    );
    if (confirmed ?? false) await cubit.clearQueue();
  }
}

class _QueueList extends StatelessWidget {
  const _QueueList({required this.state});

  final PlayerState state;

  @override
  Widget build(BuildContext context) {
    final PlayerCubit cubit = context.read<PlayerCubit>();
    return ReorderableListView.builder(
      padding: const EdgeInsets.only(bottom: 24),
      itemCount: state.queue.length,
      onReorder: (int from, int to) {
        // ReorderableListView compte l'index d'arrivée avant retrait de l'élément.
        cubit.moveInQueue(from, to > from ? to - 1 : to);
      },
      itemBuilder: (BuildContext context, int index) {
        final MediaItem item = state.queue[index];
        final bool playing = state.queueIndex == index;
        return _QueueTile(
          key: ValueKey<String>('${item.id}#$index'),
          item: item,
          index: index,
          playing: playing,
          onTap: () => cubit.skipTo(index),
          onRemove: () => cubit.removeFromQueue(index),
        );
      },
    );
  }
}

class _QueueTile extends StatelessWidget {
  const _QueueTile({
    super.key,
    required this.item,
    required this.index,
    required this.playing,
    required this.onTap,
    required this.onRemove,
  });

  final MediaItem item;
  final int index;
  final bool playing;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: playing ? AppColors.primaryOf(context).withValues(alpha: 0.13) : AppColors.background,
      child: ListTile(
        onTap: onTap,
        leading: SizedBox(
          width: 46,
          height: 46,
          child: CoverImage(
            artworkId: item.extras?['artworkId'] as String?,
            size: 120,
            radius: 8,
          ),
        ),
        title: Text(
          item.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 15,
            color: playing ? AppColors.primaryOf(context) : AppColors.text,
          ),
        ),
        subtitle: Text(
          item.artist ?? '',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (playing)
              Icon(Icons.graphic_eq_rounded, size: 18, color: AppColors.primaryOf(context))
            else
              Text(
                formatDuration(item.duration ?? Duration.zero),
                style: const TextStyle(color: AppColors.textMuted, fontSize: 12.5),
              ),
            IconButton(
              onPressed: onRemove,
              icon: const Icon(Icons.close_rounded, size: 18, color: AppColors.textMuted),
            ),
            ReorderableDragStartListener(
              index: index,
              child: const Padding(
                padding: EdgeInsets.only(right: 4),
                child: Icon(Icons.drag_handle_rounded, color: AppColors.textFaint),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
