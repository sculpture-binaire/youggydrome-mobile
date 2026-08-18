import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../bloc/library_cubit.dart';

/// Carte de compteurs de la bibliothèque (albums / artistes / playlists).
class LibraryStatsCard extends StatelessWidget {
  const LibraryStatsCard({super.key, required this.state});

  final LibraryState state;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.primaryOf(context).withValues(alpha: 0.28)),
        gradient: LinearGradient(
          colors: <Color>[
            AppColors.primaryOf(context).withValues(alpha: 0.26),
            AppColors.secondary.withValues(alpha: 0.20),
          ],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
      ),
      child: Row(
        children: <Widget>[
          _Stat(icon: Icons.album_rounded, value: state.albumCountLabel, label: 'Albums'),
          const _Separator(),
          _Stat(
            icon: Icons.mic_rounded,
            value: state.artistCount.toString(),
            label: 'Artistes',
          ),
          const _Separator(),
          _Stat(
            icon: Icons.queue_music_rounded,
            value: state.playlists.length.toString(),
            label: 'Playlists',
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.value, required this.label});

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: <Widget>[
          Icon(icon, size: 19, color: AppColors.primaryOf(context)),
          const SizedBox(height: 6),
          Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          Text(label, style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
        ],
      ),
    );
  }
}

class _Separator extends StatelessWidget {
  const _Separator();

  @override
  Widget build(BuildContext context) {
    return Container(width: 1, height: 46, color: AppColors.borderStrong);
  }
}
