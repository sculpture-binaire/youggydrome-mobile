import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/cover_image.dart';
import '../bloc/player_cubit.dart';
import '../../../../shared/cast/cast_button.dart';
import '../../../../shared/cast/cast_cubit.dart';

/// Barre de lecture compacte affichée au-dessus de la navigation.
class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  static const double height = 66;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<PlayerCubit, PlayerState>(
      buildWhen: (PlayerState a, PlayerState b) =>
          a.current != b.current || a.playing != b.playing || a.isBuffering != b.isBuffering,
      builder: (BuildContext context, PlayerState state) {
        if (!state.hasTrack) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.fromLTRB(10, 0, 10, 6),
          child: Material(
            color: AppColors.surfaceHigh,
            borderRadius: BorderRadius.circular(16),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => context.push('/player'),
              child: SizedBox(
                height: height,
                child: Column(
                  children: <Widget>[
                    const _MiniProgressBar(),
                    Expanded(child: _MiniContent(state: state)),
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

class _MiniProgressBar extends StatelessWidget {
  const _MiniProgressBar();

  @override
  Widget build(BuildContext context) {
    // En diffusion, la position vient du récepteur : le lecteur local est en
    // pause et sa position resterait figée.
    final CastState cast = context.watch<CastCubit>().state;
    if (cast.isConnected) {
      return _bar(context, cast.remoteDuration.inMilliseconds <= 0
          ? 0
          : (cast.remotePosition.inMilliseconds / cast.remoteDuration.inMilliseconds)
              .clamp(0.0, 1.0));
    }
    return StreamBuilder<PlaybackProgress>(
      stream: context.read<PlayerCubit>().progressStream,
      builder: (BuildContext context, AsyncSnapshot<PlaybackProgress> snapshot) {
        return _bar(context, snapshot.data?.fraction ?? 0);
      },
    );
  }

  Widget _bar(BuildContext context, double fraction) {
    return SizedBox(
      height: 2.5,
      child: Row(
        children: <Widget>[
          Expanded(
            flex: (fraction * 1000).round().clamp(1, 1000),
            child: DecoratedBox(
              decoration: BoxDecoration(gradient: AppColors.brandGradientHOf(context)),
              child: const SizedBox.expand(),
            ),
          ),
          Expanded(
            flex: (1000 - fraction * 1000).round().clamp(1, 1000),
            child: const ColoredBox(color: AppColors.border, child: SizedBox.expand()),
          ),
        ],
      ),
    );
  }
}

class _MiniContent extends StatelessWidget {
  const _MiniContent({required this.state});

  final PlayerState state;

  @override
  Widget build(BuildContext context) {
    final PlayerCubit cubit = context.read<PlayerCubit>();
    final CastState cast = context.watch<CastCubit>().state;
    final bool casting = cast.isConnected;
    final bool playing = casting ? cast.remotePlaying : state.playing;
    final bool buffering = casting ? false : state.isBuffering;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 46,
            height: 46,
            child: CoverImage(artworkId: state.artworkId, size: 120, radius: 10),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  state.current?.title ?? '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5),
                ),
                Text(
                  state.current?.artist ?? '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.textMuted, fontSize: 12.5),
                ),
              ],
            ),
          ),
          const CastButton(size: 22),
          IconButton(
            onPressed: casting
                ? context.read<CastCubit>().toggleRemotePlayPause
                : cubit.togglePlayPause,
            icon: buffering
                ? SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2.2, color: AppColors.primaryOf(context)),
                  )
                : Icon(
                    playing ? Icons.pause_circle_filled_rounded : Icons.play_circle_fill_rounded,
                    size: 36,
                    color: AppColors.primaryOf(context),
                  ),
          ),
          IconButton(
            onPressed: casting ? context.read<CastCubit>().remoteNext : cubit.next,
            icon: const Icon(Icons.skip_next_rounded, size: 26),
          ),
        ],
      ),
    );
  }
}
