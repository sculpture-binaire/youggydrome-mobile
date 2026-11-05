import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/brand_logo.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/cover_image.dart';
import '../../../../shared/api/api_client.dart';
import '../bloc/player_cubit.dart';
import '../../../../shared/cast/cast_button.dart';
import '../../../../shared/cast/cast_cubit.dart';

/// Lecteur plein écran (maquette « Lecture en cours »).
class PlayerPage extends StatelessWidget {
  const PlayerPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: BlocBuilder<PlayerCubit, PlayerState>(
          builder: (BuildContext context, PlayerState state) {
            if (!state.hasTrack) return const _NothingPlaying();
            return Column(
              children: <Widget>[
                const _PlayerHeader(),
                Expanded(child: _PlayerBody(state: state)),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _NothingPlaying extends StatelessWidget {
  const _NothingPlaying();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        const _PlayerHeader(),
        const Spacer(),
        const BrandLogo(size: 96),
        const SizedBox(height: 18),
        const Text(
          'Aucune lecture en cours',
          style: TextStyle(color: AppColors.textMuted),
        ),
        const SizedBox(height: 6),
        const Text(
          'Choisis un album ou une playlist pour commencer.',
          style: TextStyle(color: AppColors.textFaint, fontSize: 13),
        ),
        const Spacer(flex: 2),
      ],
    );
  }
}

class _PlayerHeader extends StatelessWidget {
  const _PlayerHeader();

  @override
  Widget build(BuildContext context) {
    final bool canPop = Navigator.of(context).canPop();
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
      child: Row(
        children: <Widget>[
          if (canPop)
            IconButton(
              onPressed: () => context.pop(),
              icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 30),
            )
          else
            const SizedBox(width: 48),
          Expanded(
            child: Column(
              children: <Widget>[
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    const BrandLogo(size: 22),
                    const SizedBox(width: 7),
                    RichText(
                      text: TextSpan(
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                        children: <InlineSpan>[
                          TextSpan(
                            text: 'Youggy',
                            style: TextStyle(
                              color: AppColors.primaryOf(context),
                            ),
                          ),
                          const TextSpan(text: 'Drome'),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                BlocBuilder<CastCubit, CastState>(
                  buildWhen: (CastState a, CastState b) =>
                      a.connection != b.connection ||
                      a.deviceName != b.deviceName,
                  builder: (BuildContext context, CastState cast) => Text(
                    cast.isConnected
                        ? 'Diffusion sur ${cast.deviceName ?? 'Chromecast'}'
                        : 'Lecture en cours',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: cast.isConnected
                          ? AppColors.primaryOf(context)
                          : AppColors.textMuted,
                      fontSize: 12.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const CastButton(),
        ],
      ),
    );
  }
}

class _PlayerBody extends StatelessWidget {
  const _PlayerBody({required this.state});

  final PlayerState state;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
      child: Column(
        children: <Widget>[
          _Artwork(state: state),
          const SizedBox(height: 26),
          _TrackTitle(state: state),
          const SizedBox(height: 18),
          const _SeekBar(),
          const SizedBox(height: 12),
          _Controls(state: state),
          const SizedBox(height: 24),
          _ActionBar(state: state),
        ],
      ),
    );
  }
}

class _Artwork extends StatelessWidget {
  const _Artwork({required this.state});

  final PlayerState state;

  @override
  Widget build(BuildContext context) {
    final double side = MediaQuery.sizeOf(context).width - 100;
    return Container(
      width: side,
      height: side,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppColors.glowOf(context, blur: 44),
        border: Border.all(
          color: AppColors.primaryOf(context).withValues(alpha: 0.35),
          width: 1.4,
        ),
      ),
      child: CoverImage(artworkId: state.artworkId, size: 800, radius: 19),
    );
  }
}

class _TrackTitle extends StatelessWidget {
  const _TrackTitle({required this.state});

  final PlayerState state;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(
                    Icons.graphic_eq_rounded,
                    size: 15,
                    color: AppColors.primaryOf(context),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    state.playing ? 'EN COURS' : 'EN PAUSE',
                    style: TextStyle(
                      color: AppColors.primaryOf(context),
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.1,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                state.current?.title ?? '',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 27,
                  fontWeight: FontWeight.w800,
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                state.current?.artist ?? '',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ).copyWith(color: AppColors.primaryOf(context)),
              ),
              if (state.current?.album != null)
                Text(
                  state.current!.album!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 14,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        _FavoriteButton(state: state),
      ],
    );
  }
}

/// Cœur du titre courant : bascule optimiste, annulée si l'API refuse.
class _FavoriteButton extends StatefulWidget {
  const _FavoriteButton({required this.state});

  final PlayerState state;

  @override
  State<_FavoriteButton> createState() => _FavoriteButtonState();
}

class _FavoriteButtonState extends State<_FavoriteButton> {
  bool? _override;
  String? _overrideSongId;

  bool get _starred {
    final bool initial =
        widget.state.current?.extras?['starred'] as bool? ?? false;
    if (_overrideSongId != widget.state.currentSongId) return initial;
    return _override ?? initial;
  }

  Future<void> _toggle() async {
    final String? songId = widget.state.currentSongId;
    if (songId == null) return;
    final bool next = !_starred;
    setState(() {
      _override = next;
      _overrideSongId = songId;
    });
    try {
      await sl<ApiClient>().setStarred(starred: next, songId: songId);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _override = !next);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: _toggle,
      iconSize: 28,
      style: IconButton.styleFrom(
        backgroundColor: AppColors.surface,
        shape: const CircleBorder(side: BorderSide(color: AppColors.border)),
        padding: const EdgeInsets.all(12),
      ),
      icon: Icon(
        _starred ? Icons.favorite_rounded : Icons.favorite_border_rounded,
        color: _starred ? AppColors.accent : AppColors.text,
      ),
    );
  }
}

class _SeekBar extends StatefulWidget {
  const _SeekBar();

  @override
  State<_SeekBar> createState() => _SeekBarState();
}

class _SeekBarState extends State<_SeekBar> {
  double? _dragValue;

  @override
  Widget build(BuildContext context) {
    final CastState cast = context.watch<CastCubit>().state;
    if (cast.isConnected) {
      return _buildBar(
        context,
        position: cast.remotePosition,
        total: cast.remoteDuration,
        onSeek: (Duration d) => context.read<CastCubit>().remoteSeek(d),
      );
    }
    return StreamBuilder<PlaybackProgress>(
      stream: context.read<PlayerCubit>().progressStream,
      builder:
          (BuildContext context, AsyncSnapshot<PlaybackProgress> snapshot) {
            final PlaybackProgress progress =
                snapshot.data ?? const PlaybackProgress();
            return _buildBar(
              context,
              position: progress.position,
              total: progress.total,
              onSeek: (Duration d) => context.read<PlayerCubit>().seek(d),
            );
          },
    );
  }

  Widget _buildBar(
    BuildContext context, {
    required Duration position,
    required Duration total,
    required ValueChanged<Duration> onSeek,
  }) {
    final double max = total.inMilliseconds.toDouble();
    final double value =
        _dragValue ??
        position.inMilliseconds.toDouble().clamp(0, max <= 0 ? 1 : max);
    return Column(
      children: <Widget>[
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
            trackShape: const RoundedRectSliderTrackShape(),
          ),
          child: Slider(
            value: max <= 0 ? 0 : value,
            max: max <= 0 ? 1 : max,
            onChanged: max <= 0
                ? null
                : (double v) => setState(() => _dragValue = v),
            onChangeEnd: (double v) {
              setState(() => _dragValue = null);
              onSeek(Duration(milliseconds: v.round()));
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Text(
                formatDuration(Duration(milliseconds: value.round())),
                style: const TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 12.5,
                ),
              ),
              Text(
                formatDuration(total),
                style: const TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 12.5,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Controls extends StatelessWidget {
  const _Controls({required this.state});

  final PlayerState state;

  @override
  Widget build(BuildContext context) {
    final PlayerCubit cubit = context.read<PlayerCubit>();
    final CastCubit cast = context.watch<CastCubit>();
    final bool casting = cast.state.isConnected;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        _CircleToggle(
          icon: Icons.shuffle_rounded,
          active: state.shuffleEnabled,
          onPressed: cubit.toggleShuffle,
        ),
        IconButton(
          onPressed: casting ? cast.remotePrevious : cubit.previous,
          iconSize: 38,
          icon: const Icon(Icons.skip_previous_rounded),
        ),
        _BigPlayButton(state: state),
        IconButton(
          onPressed: casting ? cast.remoteNext : cubit.next,
          iconSize: 38,
          icon: const Icon(Icons.skip_next_rounded),
        ),
        _CircleToggle(
          icon: state.repeatMode == AudioServiceRepeatMode.one
              ? Icons.repeat_one_rounded
              : Icons.repeat_rounded,
          active: state.repeatMode != AudioServiceRepeatMode.none,
          onPressed: cubit.cycleRepeat,
        ),
      ],
    );
  }
}

class _BigPlayButton extends StatelessWidget {
  const _BigPlayButton({required this.state});

  final PlayerState state;

  @override
  Widget build(BuildContext context) {
    final CastState cast = context.watch<CastCubit>().state;
    final bool casting = cast.isConnected;
    final bool playing = casting ? cast.remotePlaying : state.playing;
    final bool buffering = casting ? false : state.isBuffering;
    return Container(
      width: 76,
      height: 76,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: AppColors.brandGradientOf(context),
        boxShadow: AppColors.glowOf(context, blur: 26),
      ),
      child: IconButton(
        onPressed: casting
            ? context.read<CastCubit>().toggleRemotePlayPause
            : context.read<PlayerCubit>().togglePlayPause,
        iconSize: 42,
        color: Colors.white,
        icon: buffering
            ? const SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(
                  strokeWidth: 2.6,
                  color: Colors.white,
                ),
              )
            : Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
      ),
    );
  }
}

class _CircleToggle extends StatelessWidget {
  const _CircleToggle({
    required this.icon,
    required this.active,
    required this.onPressed,
  });

  final IconData icon;
  final bool active;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.bottomCenter,
      children: <Widget>[
        IconButton(
          onPressed: onPressed,
          iconSize: 22,
          style: IconButton.styleFrom(
            backgroundColor: AppColors.surface,
            shape: const CircleBorder(
              side: BorderSide(color: AppColors.border),
            ),
            padding: const EdgeInsets.all(11),
          ),
          icon: Icon(
            icon,
            color: active ? AppColors.primaryOf(context) : AppColors.textMuted,
          ),
        ),
        if (active)
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.primaryOf(context),
            ),
          ),
      ],
    );
  }
}

/// Barre d'actions du bas : file d'attente, volume, options.
class _ActionBar extends StatelessWidget {
  const _ActionBar({required this.state});

  final PlayerState state;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: <Widget>[
          _ActionItem(
            icon: Icons.queue_music_rounded,
            label: 'File d’attente',
            onTap: () => context.push('/queue'),
          ),
          _ActionItem(
            icon: Icons.volume_up_rounded,
            label: 'Volume',
            onTap: () => _showVolumeSheet(context),
          ),
          _ActionItem(
            icon: Icons.more_horiz_rounded,
            label: 'Plus',
            onTap: () => _showMoreSheet(context, state),
          ),
        ],
      ),
    );
  }

  void _showVolumeSheet(BuildContext context) {
    final PlayerCubit cubit = context.read<PlayerCubit>();
    showModalBottomSheet<void>(
      context: context,
      builder: (BuildContext sheetContext) => _VolumeSheet(cubit: cubit),
    );
  }

  void _showMoreSheet(BuildContext context, PlayerState state) {
    final String? albumId = state.current?.extras?['albumId'] as String?;
    final String? artistId = state.current?.extras?['artistId'] as String?;
    showModalBottomSheet<void>(
      context: context,
      builder: (BuildContext sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (albumId != null)
              ListTile(
                leading: const Icon(Icons.album_rounded),
                title: const Text('Voir l’album'),
                onTap: () {
                  sheetContext.pop();
                  context.push('/album/$albumId');
                },
              ),
            if (artistId != null)
              ListTile(
                leading: const Icon(Icons.person_rounded),
                title: const Text('Voir l’artiste'),
                onTap: () {
                  sheetContext.pop();
                  context.push('/artist/$artistId');
                },
              ),
            ListTile(
              leading: const Icon(Icons.share_rounded),
              title: const Text('Partager'),
              onTap: () {
                sheetContext.pop();
                final String title = state.current?.title ?? '';
                final String artist = state.current?.artist ?? '';
                SharePlus.instance.share(ShareParams(text: '$artist — $title'));
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _VolumeSheet extends StatelessWidget {
  const _VolumeSheet({required this.cubit});

  final PlayerCubit cubit;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<PlayerCubit, PlayerState>(
      bloc: cubit,
      buildWhen: (PlayerState a, PlayerState b) => a.volume != b.volume,
      builder: (BuildContext context, PlayerState state) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Text(
                'Volume',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
              ),
              Row(
                children: <Widget>[
                  const Icon(
                    Icons.volume_mute_rounded,
                    color: AppColors.textMuted,
                  ),
                  Expanded(
                    child: Slider(
                      value: state.volume,
                      onChanged: cubit.setVolume,
                    ),
                  ),
                  const Icon(
                    Icons.volume_up_rounded,
                    color: AppColors.textMuted,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionItem extends StatelessWidget {
  const _ActionItem({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Column(
          children: <Widget>[
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.primaryOf(context).withValues(alpha: 0.16),
              ),
              child: Icon(icon, size: 20, color: AppColors.primaryOf(context)),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: const TextStyle(
                fontSize: 11.5,
                color: AppColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
