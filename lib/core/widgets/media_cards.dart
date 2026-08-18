import 'package:flutter/material.dart';

import '../../shared/models/subsonic_album.dart';
import '../../shared/models/subsonic_artist.dart';
import '../../shared/models/subsonic_playlist.dart';
import '../../shared/models/subsonic_song.dart';
import '../theme/app_colors.dart';
import '../utils/formatters.dart';
import 'cover_image.dart';

/// Carte d'album des carrousels : pochette, titre, artiste, année.
class AlbumCard extends StatelessWidget {
  const AlbumCard({
    super.key,
    required this.album,
    required this.onTap,
    this.onPlay,
    this.width = 150,
  });

  final SubsonicAlbum album;
  final VoidCallback onTap;
  final VoidCallback? onPlay;
  final double width;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Stack(
              children: <Widget>[
                SizedBox(
                  width: width,
                  height: width,
                  child: CoverImage(artworkId: album.artworkId, size: 400, radius: 16),
                ),
                if (onPlay != null)
                  Positioned(left: 8, bottom: 8, child: _PlayBadge(onTap: onPlay!)),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              album.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5),
            ),
            const SizedBox(height: 3),
            Text(
              album.artist ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
            ),
            if (album.year != null)
              Text(
                album.year.toString(),
                style: const TextStyle(color: AppColors.textFaint, fontSize: 12),
              ),
          ],
        ),
      ),
    );
  }
}

/// Pastille de lecture translucide posée sur une pochette.
class _PlayBadge extends StatelessWidget {
  const _PlayBadge({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.92),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: const Padding(
          padding: EdgeInsets.all(6),
          child: Icon(Icons.play_arrow_rounded, color: AppColors.backgroundDeep, size: 22),
        ),
      ),
    );
  }
}

/// Vignette ronde d'artiste, anneau dégradé comme dans les maquettes.
class ArtistCard extends StatelessWidget {
  const ArtistCard({
    super.key,
    required this.artist,
    required this.onTap,
    this.diameter = 116,
    this.subtitle,
  });

  final SubsonicArtist artist;
  final VoidCallback onTap;
  final double diameter;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: diameter + 12,
      child: InkWell(
        borderRadius: BorderRadius.circular(diameter),
        onTap: onTap,
        child: Column(
          children: <Widget>[
            Container(
              width: diameter,
              height: diameter,
              padding: const EdgeInsets.all(2.5),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: AppColors.brandGradientOf(context),
              ),
              child: ClipOval(
                child: CoverImage(artworkId: artist.artworkId, size: 300, radius: diameter),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              artist.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
            ),
            Text(
              subtitle ?? pluralize(artist.albumCount ?? artist.albums.length, 'album'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: AppColors.textMuted, fontSize: 12.5),
            ),
          ],
        ),
      ),
    );
  }
}

/// Carte de playlist : mosaïque de pochettes ou dégradé décoratif si vide.
class PlaylistCard extends StatelessWidget {
  const PlaylistCard({
    super.key,
    required this.playlist,
    required this.onTap,
    this.width = 150,
    this.gradientIndex = 0,
  });

  final SubsonicPlaylist playlist;
  final VoidCallback onTap;
  final double width;
  final int gradientIndex;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            SizedBox(
              width: width,
              height: width,
              child: PlaylistMosaic(
                playlist: playlist,
                gradientIndex: gradientIndex,
                radius: 16,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              playlist.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5),
            ),
            Text(
              pluralize(playlist.trackCount, 'titre'),
              style: const TextStyle(color: AppColors.textMuted, fontSize: 12.5),
            ),
          ],
        ),
      ),
    );
  }
}

/// Mosaïque 2×2 des premières pochettes d'une playlist.
class PlaylistMosaic extends StatelessWidget {
  const PlaylistMosaic({
    super.key,
    required this.playlist,
    this.gradientIndex = 0,
    this.radius = 16,
  });

  final SubsonicPlaylist playlist;
  final int gradientIndex;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final List<String> ids = playlist.mosaicArtworkIds;
    if (ids.isEmpty) return _placeholder();
    if (ids.length < 4) {
      return CoverImage(artworkId: ids.first, size: 400, radius: radius);
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: GridView.count(
        crossAxisCount: 2,
        physics: const NeverScrollableScrollPhysics(),
        children: ids
            .map((String id) => CoverImage(artworkId: id, size: 200, radius: 0))
            .toList(growable: false),
      ),
    );
  }

  Widget _placeholder() {
    final List<Color> colors =
        AppColors.mixGradients[gradientIndex % AppColors.mixGradients.length];
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: colors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(radius),
      ),
      child: const Center(
        child: Icon(Icons.queue_music_rounded, color: Colors.white70, size: 40),
      ),
    );
  }
}

/// Ligne de titre réutilisée par l'album, la playlist, la recherche et la file.
class SongTile extends StatelessWidget {
  const SongTile({
    super.key,
    required this.song,
    required this.onTap,
    this.leading,
    this.trailing,
    this.playing = false,
    this.showArtwork = false,
    this.subtitle,
  });

  final SubsonicSong song;
  final VoidCallback onTap;
  final Widget? leading;
  final Widget? trailing;
  final bool playing;
  final bool showArtwork;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: playing ? AppColors.primaryOf(context).withValues(alpha: 0.13) : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: <Widget>[
              if (leading != null) ...<Widget>[
                SizedBox(width: 30, child: Center(child: leading)),
                const SizedBox(width: 10),
              ],
              if (showArtwork) ...<Widget>[
                SizedBox(
                  width: 46,
                  height: 46,
                  child: CoverImage(artworkId: song.artworkId, size: 120, radius: 8),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      song.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                        color: playing ? AppColors.primaryOf(context) : AppColors.text,
                      ),
                    ),
                    if (subtitle != null || song.artist != null)
                      Text(
                        subtitle ?? song.artist!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Text(
                formatSeconds(song.duration),
                style: TextStyle(
                  color: playing ? AppColors.primaryOf(context) : AppColors.textMuted,
                  fontSize: 13,
                  fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
        ),
      ),
    );
  }
}
