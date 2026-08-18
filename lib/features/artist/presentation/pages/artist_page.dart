import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/cover_image.dart';
import '../../../../core/widgets/gradient_button.dart';
import '../../../../core/widgets/horizontal_carousel.dart';
import '../../../../core/widgets/media_cards.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../../core/widgets/song_action_sheet.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../../shared/api/api_client.dart';
import '../../../../shared/audio/playback_service.dart';
import '../../../../shared/models/subsonic_album.dart';
import '../../../../shared/models/subsonic_artist.dart';
import '../../../../shared/models/subsonic_song.dart';
import '../../../player/presentation/widgets/player_dock.dart';
import '../bloc/artist_cubit.dart';

/// Détail d'un artiste : bandeau, compteurs réels, titres, albums, biographie.
class ArtistPage extends StatelessWidget {
  const ArtistPage({super.key, required this.artistId});

  final String artistId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider<ArtistCubit>(
      create: (BuildContext context) =>
          ArtistCubit(api: sl<ApiClient>(), artistId: artistId)..load(),
      child: const _ArtistView(),
    );
  }
}

class _ArtistView extends StatelessWidget {
  const _ArtistView();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      bottomNavigationBar: const PlayerDock(),
      body: BlocBuilder<ArtistCubit, ArtistState>(
        builder: (BuildContext context, ArtistState state) {
          if (state.status == ArtistStatus.loading) {
            return const SafeArea(child: LoadingView(height: 320));
          }
          if (state.status == ArtistStatus.failed || state.artist == null) {
            return SafeArea(
              child: ErrorView(
                message: state.errorMessage ?? 'Artiste introuvable.',
                onRetry: context.read<ArtistCubit>().load,
              ),
            );
          }
          return _ArtistContent(state: state);
        },
      ),
    );
  }
}

class _ArtistContent extends StatelessWidget {
  const _ArtistContent({required this.state});

  final ArtistState state;

  @override
  Widget build(BuildContext context) {
    final SubsonicArtist artist = state.artist!;
    return CustomScrollView(
      slivers: <Widget>[
        _ArtistBanner(artist: artist, info: state.info),
        SliverToBoxAdapter(child: _Stats(state: state)),
        SliverToBoxAdapter(child: _Actions(state: state)),
        if (state.topSongs.isNotEmpty) ...<Widget>[
          const SliverToBoxAdapter(child: SectionHeader(title: 'Titres')),
          SliverList.builder(
            itemCount: state.topSongs.length,
            itemBuilder: (BuildContext context, int index) => _TopSongRow(
              songs: state.topSongs,
              index: index,
            ),
          ),
        ],
        if (artist.albums.isNotEmpty) SliverToBoxAdapter(child: _Albums(albums: artist.albums)),
        if (state.info?.biography != null)
          SliverToBoxAdapter(child: _Biography(text: state.info!.biography!)),
        const SliverToBoxAdapter(child: SizedBox(height: 28)),
      ],
    );
  }
}

class _ArtistBanner extends StatelessWidget {
  const _ArtistBanner({required this.artist, this.info});

  final SubsonicArtist artist;
  final ArtistInfo? info;

  @override
  Widget build(BuildContext context) {
    return SliverAppBar(
      expandedHeight: 300,
      pinned: true,
      backgroundColor: AppColors.background,
      leading: IconButton(
        onPressed: () => context.pop(),
        icon: const Icon(Icons.arrow_back_rounded),
        style: IconButton.styleFrom(backgroundColor: Colors.black38),
      ),
      flexibleSpace: FlexibleSpaceBar(
        titlePadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        title: Text(
          artist.name.toUpperCase(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w900, letterSpacing: 0.5),
        ),
        background: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            CoverImage(artworkId: artist.artworkId, size: 800, radius: 0),
            const DecoratedBox(
              decoration: BoxDecoration(gradient: AppColors.scrimGradient),
              child: SizedBox.expand(),
            ),
          ],
        ),
      ),
    );
  }
}

class _Stats extends StatelessWidget {
  const _Stats({required this.state});

  final ArtistState state;

  @override
  Widget build(BuildContext context) {
    final SubsonicArtist artist = state.artist!;
    final int albumCount = artist.albumCount ?? artist.albums.length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
      child: Text(
        state.songCount > 0
            ? '${pluralize(albumCount, 'album')} · ${pluralize(state.songCount, 'titre')}'
            : pluralize(albumCount, 'album'),
        style: const TextStyle(color: AppColors.textMuted, fontSize: 13.5),
      ),
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({required this.state});

  final ArtistState state;

  @override
  Widget build(BuildContext context) {
    final SubsonicArtist artist = state.artist!;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
      child: Row(
        children: <Widget>[
          Expanded(
            child: GradientButton(
              label: 'Aléatoire',
              icon: Icons.shuffle_rounded,
              onPressed: () => _shuffle(context),
            ),
          ),
          const SizedBox(width: 10),
          GhostButton(
            width: 58,
            active: artist.starred,
            onPressed: context.read<ArtistCubit>().toggleFavorite,
            child: Icon(
              artist.starred ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              color: artist.starred ? AppColors.accent : AppColors.text,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _shuffle(BuildContext context) async {
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final ArtistCubit cubit = context.read<ArtistCubit>();
    messenger.showSnackBar(
      const SnackBar(content: Text('Préparation de la lecture aléatoire…')),
    );
    final List<SubsonicSong> songs = await cubit.allSongs();
    if (songs.isEmpty) {
      messenger.showSnackBar(const SnackBar(content: Text('Aucun titre disponible.')));
      return;
    }
    await sl<PlaybackService>().shuffleSongs(songs);
  }
}

class _TopSongRow extends StatelessWidget {
  const _TopSongRow({required this.songs, required this.index});

  final List<SubsonicSong> songs;
  final int index;

  @override
  Widget build(BuildContext context) {
    final SubsonicSong song = songs[index];
    return SongTile(
      song: song,
      showArtwork: true,
      subtitle: song.album,
      leading: Text(
        '${index + 1}',
        style: const TextStyle(color: AppColors.textMuted, fontSize: 13.5),
      ),
      trailing: IconButton(
        onPressed: () => showSongActions(context, song),
        icon: const Icon(Icons.more_vert_rounded, size: 18, color: AppColors.textMuted),
      ),
      onTap: () => sl<PlaybackService>().playSongs(songs, startIndex: index),
    );
  }
}

class _Albums extends StatelessWidget {
  const _Albums({required this.albums});

  final List<SubsonicAlbum> albums;

  @override
  Widget build(BuildContext context) {
    final List<SubsonicAlbum> sorted = <SubsonicAlbum>[...albums]
      ..sort((SubsonicAlbum a, SubsonicAlbum b) => (b.year ?? 0).compareTo(a.year ?? 0));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const SectionHeader(title: 'Albums'),
        HorizontalCarousel(
          height: 218,
          itemCount: sorted.length,
          itemBuilder: (BuildContext context, int index) => AlbumCard(
            album: sorted[index],
            onTap: () => context.push('/album/${sorted[index].id}'),
          ),
        ),
      ],
    );
  }
}

class _Biography extends StatefulWidget {
  const _Biography({required this.text});

  final String text;

  @override
  State<_Biography> createState() => _BiographyState();
}

class _BiographyState extends State<_Biography> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const SectionHeader(title: 'À propos'),
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 20),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                widget.text,
                maxLines: _expanded ? null : 4,
                overflow: _expanded ? TextOverflow.visible : TextOverflow.ellipsis,
                style: const TextStyle(color: AppColors.textMuted, height: 1.5, fontSize: 13.5),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => setState(() => _expanded = !_expanded),
                  style: TextButton.styleFrom(foregroundColor: AppColors.primaryOf(context)),
                  child: Text(_expanded ? 'Réduire' : 'Plus'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
