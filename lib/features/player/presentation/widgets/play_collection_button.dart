import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/gradient_button.dart';
import '../../../../shared/cast/cast_cubit.dart';
import '../bloc/player_cubit.dart';

/// Bouton principal de lecture d'une collection (album, playlist…).
///
/// Il ne se contente pas de lancer la lecture : dès que le titre courant
/// appartient à [songIds], il devient « Pause » puis « Reprendre ». Sans cela,
/// rien à l'écran ne signale que la lecture a démarré, puisque les pages de
/// détail sont hors de la coquille à onglets qui porte le mini-lecteur.
///
/// Quand une diffusion Cast est en cours, c'est l'état du récepteur qui pilote
/// le bouton, comme dans le mini-lecteur et le lecteur plein écran.
class PlayCollectionButton extends StatelessWidget {
  const PlayCollectionButton({
    super.key,
    required this.songIds,
    required this.onPlay,
    this.label = 'Écouter',
  });

  /// Identifiants Subsonic des titres de la collection affichée.
  final List<String> songIds;

  /// Démarre la lecture de la collection depuis le début.
  final VoidCallback? onPlay;

  /// Libellé au repos (« Écouter » pour un album, « Lire » pour une playlist).
  final String label;

  @override
  Widget build(BuildContext context) {
    final String? currentSongId =
        context.select<PlayerCubit, String?>((PlayerCubit cubit) => cubit.state.currentSongId);
    final bool localPlaying =
        context.select<PlayerCubit, bool>((PlayerCubit cubit) => cubit.state.playing);
    final CastState cast = context.watch<CastCubit>().state;

    final bool casting = cast.isConnected;
    final bool playing = casting ? cast.remotePlaying : localPlaying;
    final bool isCurrent = currentSongId != null && songIds.contains(currentSongId);

    if (!isCurrent) {
      return GradientButton(
        label: label,
        icon: Icons.play_arrow_rounded,
        onPressed: songIds.isEmpty ? null : onPlay,
      );
    }

    void toggle() {
      if (casting) {
        context.read<CastCubit>().toggleRemotePlayPause();
      } else {
        context.read<PlayerCubit>().togglePlayPause();
      }
    }

    return GradientButton(
      label: playing ? 'Pause' : 'Reprendre',
      icon: playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
      onPressed: toggle,
    );
  }
}
