import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/player_cubit.dart';
import 'mini_player.dart';

/// Mini-lecteur pour les écrans hors coquille à onglets (album, artiste,
/// playlist, file d'attente).
///
/// Ces écrans sont des routes de premier niveau : sans ce socle, lancer une
/// lecture depuis une page d'album ne laissait aucune trace visible tant qu'on
/// n'était pas revenu sur un onglet.
///
/// À poser en `bottomNavigationBar` du Scaffold : rien n'est rendu (pas même la
/// marge de sécurité) tant qu'aucun titre n'est chargé.
class PlayerDock extends StatelessWidget {
  const PlayerDock({super.key});

  @override
  Widget build(BuildContext context) {
    final bool hasTrack =
        context.select<PlayerCubit, bool>((PlayerCubit cubit) => cubit.state.hasTrack);
    if (!hasTrack) return const SizedBox.shrink();
    return const SafeArea(top: false, child: MiniPlayer());
  }
}
