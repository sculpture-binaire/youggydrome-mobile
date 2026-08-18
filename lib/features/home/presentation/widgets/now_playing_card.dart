import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/cover_image.dart';
import '../../../player/presentation/bloc/player_cubit.dart';

/// Grande carte « En cours » de l'accueil, avec contrôles de transport.
class NowPlayingCard extends StatelessWidget {
  const NowPlayingCard({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<PlayerCubit, PlayerState>(
      buildWhen: (PlayerState a, PlayerState b) =>
          a.current != b.current || a.playing != b.playing || a.isBuffering != b.isBuffering,
      builder: (BuildContext context, PlayerState state) {
        if (!state.hasTrack) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
          child: Material(
            borderRadius: BorderRadius.circular(20),
            clipBehavior: Clip.antiAlias,
            color: AppColors.surface,
            child: InkWell(
              onTap: () => context.push('/player'),
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: <Color>[
                      AppColors.primaryOf(context).withValues(alpha: 0.30),
                      AppColors.secondary.withValues(alpha: 0.22),
                    ],
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                  ),
                  border: Border.all(color: AppColors.primaryOf(context).withValues(alpha: 0.28)),
                  borderRadius: BorderRadius.circular(20),
                ),
                padding: const EdgeInsets.all(14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    SizedBox(
                      width: 104,
                      height: 104,
                      child: CoverImage(artworkId: state.artworkId, size: 300, radius: 12),
                    ),
                    const SizedBox(width: 14),
                    Expanded(child: _Details(state: state)),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Details extends StatelessWidget {
  const _Details({required this.state});

  final PlayerState state;

  @override
  Widget build(BuildContext context) {
    final PlayerCubit cubit = context.read<PlayerCubit>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Icon(Icons.graphic_eq_rounded, size: 14, color: AppColors.primaryOf(context)),
            const SizedBox(width: 5),
            Text(
              state.playing ? 'EN COURS' : 'EN PAUSE',
              style: TextStyle(
                color: AppColors.primaryOf(context),
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.1,
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        Text(
          state.current?.title ?? '',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        Text(
          state.current?.artist ?? '',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
        ),
        const SizedBox(height: 8),
        const _Progress(),
        Row(
          children: <Widget>[
            IconButton(
              onPressed: cubit.previous,
              iconSize: 24,
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.skip_previous_rounded),
            ),
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: AppColors.brandGradientOf(context),
                boxShadow: AppColors.glowOf(context, blur: 14),
              ),
              child: IconButton(
                onPressed: cubit.togglePlayPause,
                iconSize: 24,
                color: Colors.white,
                padding: EdgeInsets.zero,
                icon: Icon(state.playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
              ),
            ),
            IconButton(
              onPressed: cubit.next,
              iconSize: 24,
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.skip_next_rounded),
            ),
          ],
        ),
      ],
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<PlaybackProgress>(
      stream: context.read<PlayerCubit>().progressStream,
      builder: (BuildContext context, AsyncSnapshot<PlaybackProgress> snapshot) {
        final PlaybackProgress progress = snapshot.data ?? const PlaybackProgress();
        return Column(
          children: <Widget>[
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: progress.fraction,
                minHeight: 4,
                backgroundColor: AppColors.borderStrong,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Text(
                  formatDuration(progress.position),
                  style: const TextStyle(color: AppColors.textMuted, fontSize: 11),
                ),
                Text(
                  formatDuration(progress.total),
                  style: const TextStyle(color: AppColors.textMuted, fontSize: 11),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}
