import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/cover_image.dart';
import '../../../../core/widgets/filter_chips.dart';
import '../../../../core/widgets/media_cards.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../../core/widgets/song_action_sheet.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../../shared/api/api_client.dart';
import '../../../../shared/audio/playback_service.dart';
import '../../../../shared/data/library_scope.dart';
import '../../../../shared/models/subsonic_album.dart';
import '../../../../shared/models/subsonic_artist.dart';
import '../../../../shared/models/subsonic_playlist.dart';
import '../../../../shared/models/subsonic_song.dart';
import '../bloc/library_cubit.dart';
import '../widgets/library_stats_card.dart';

/// Bibliothèque : onglets Albums / Artistes / Playlists / Favoris.
class LibraryPage extends StatelessWidget {
  const LibraryPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<LibraryCubit>(
      create: (BuildContext context) =>
          LibraryCubit(api: sl<ApiClient>(), scope: sl<LibraryScope>())..load(),
      child: const _LibraryView(),
    );
  }
}

class _LibraryView extends StatelessWidget {
  const _LibraryView();

  static const List<FilterChipOption<LibraryTab>> _tabs = <FilterChipOption<LibraryTab>>[
    FilterChipOption<LibraryTab>(
        value: LibraryTab.albums, label: 'Albums', icon: Icons.album_rounded),
    FilterChipOption<LibraryTab>(
        value: LibraryTab.artists, label: 'Artistes', icon: Icons.mic_rounded),
    FilterChipOption<LibraryTab>(
        value: LibraryTab.playlists, label: 'Playlists', icon: Icons.queue_music_rounded),
    FilterChipOption<LibraryTab>(
        value: LibraryTab.favorites, label: 'Favoris', icon: Icons.favorite_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LibraryCubit, LibraryState>(
      builder: (BuildContext context, LibraryState state) {
        return RefreshIndicator(
          color: AppColors.primaryOf(context),
          backgroundColor: AppColors.surface,
          onRefresh: context.read<LibraryCubit>().load,
          child: _content(context, state),
        );
      },
    );
  }

  Widget _content(BuildContext context, LibraryState state) {
    if (state.status == LibraryStatus.failed) {
      return ListView(
        children: <Widget>[
          const _LibraryHeader(),
          ErrorView(
            message: state.errorMessage ?? 'Chargement impossible.',
            onRetry: context.read<LibraryCubit>().load,
          ),
        ],
      );
    }
    return NotificationListener<ScrollEndNotification>(
      onNotification: (ScrollEndNotification notification) {
        final ScrollMetrics m = notification.metrics;
        if (state.tab == LibraryTab.albums && m.extentAfter < 400) {
          context.read<LibraryCubit>().loadMoreAlbums();
        }
        return false;
      },
      child: ListView(
        padding: const EdgeInsets.only(bottom: 28),
        children: <Widget>[
          const _LibraryHeader(),
          FilterChipsBar<LibraryTab>(
            options: _tabs,
            selected: state.tab,
            onSelected: context.read<LibraryCubit>().selectTab,
          ),
          const SizedBox(height: 14),
          LibraryStatsCard(state: state),
          if (state.status == LibraryStatus.loading && state.albums.isEmpty)
            const LoadingView(height: 240)
          else
            ..._tabContent(context, state),
        ],
      ),
    );
  }

  List<Widget> _tabContent(BuildContext context, LibraryState state) {
    return switch (state.tab) {
      LibraryTab.albums => _albumsTab(state),
      LibraryTab.artists => _artistsTab(state),
      LibraryTab.playlists => _playlistsTab(context, state),
      LibraryTab.favorites => _favoritesTab(state),
    };
  }

  List<Widget> _albumsTab(LibraryState state) {
    return <Widget>[
      if (state.essentials.isNotEmpty) ...<Widget>[
        const SectionHeader(title: 'Les essentiels'),
        _AlbumGrid(albums: state.essentials, shrink: true),
      ],
      const SectionHeader(title: 'Tous les albums'),
      _AlbumGrid(albums: state.albums),
      if (state.loadingMore) const LoadingView(height: 80),
    ];
  }

  List<Widget> _artistsTab(LibraryState state) {
    if (state.artistIndex.isEmpty) {
      return const <Widget>[EmptyView(message: 'Aucun artiste dans la bibliothèque.')];
    }
    return state.artistIndex
        .map((ArtistIndexEntry entry) => _ArtistLetterGroup(entry: entry))
        .toList(growable: false);
  }

  List<Widget> _playlistsTab(BuildContext context, LibraryState state) {
    if (state.playlists.isEmpty) {
      return const <Widget>[
        EmptyView(
          message: 'Aucune playlist.\nCrée-en une depuis le menu d’un titre.',
          icon: Icons.queue_music_rounded,
        ),
      ];
    }
    return <Widget>[
      const SectionHeader(title: 'Vos playlists'),
      ...List<Widget>.generate(state.playlists.length, (int index) {
        final SubsonicPlaylist playlist = state.playlists[index];
        return ListTile(
          onTap: () => context.push('/playlist/${playlist.id}'),
          leading: SizedBox(
            width: 52,
            height: 52,
            child: PlaylistMosaic(playlist: playlist, gradientIndex: index, radius: 10),
          ),
          title: Text(playlist.name, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(pluralize(playlist.trackCount, 'titre')),
          trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.textFaint),
        );
      }),
    ];
  }

  List<Widget> _favoritesTab(LibraryState state) {
    if (state.favorites.isEmpty) {
      return const <Widget>[
        EmptyView(
          message: 'Aucun favori.\nAppuie sur ♥ pour en ajouter.',
          icon: Icons.favorite_border_rounded,
        ),
      ];
    }
    return <Widget>[
      if (state.favorites.albums.isNotEmpty) ...<Widget>[
        const SectionHeader(title: 'Albums aimés'),
        _AlbumGrid(albums: state.favorites.albums, shrink: true),
      ],
      if (state.favorites.artists.isNotEmpty) ...<Widget>[
        const SectionHeader(title: 'Artistes aimés'),
        _ArtistLetterGroup(
          entry: ArtistIndexEntry(letter: '', artists: state.favorites.artists),
        ),
      ],
      if (state.favorites.songs.isNotEmpty) ...<Widget>[
        const SectionHeader(title: 'Titres aimés'),
        _FavoriteSongs(songs: state.favorites.songs),
      ],
    ];
  }
}

class _LibraryHeader extends StatelessWidget {
  const _LibraryHeader();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 16),
      child: TwoToneTitle(first: 'Biblio', second: 'thèque'),
    );
  }
}

class _AlbumGrid extends StatelessWidget {
  const _AlbumGrid({required this.albums, this.shrink = false});

  final List<SubsonicAlbum> albums;
  final bool shrink;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 20),
      itemCount: shrink ? albums.take(6).length : albums.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 18,
        crossAxisSpacing: 14,
        childAspectRatio: 0.72,
      ),
      itemBuilder: (BuildContext context, int index) {
        final SubsonicAlbum album = albums[index];
        return AlbumCard(
          album: album,
          width: double.infinity,
          onTap: () => context.push('/album/${album.id}'),
        );
      },
    );
  }
}

class _ArtistLetterGroup extends StatelessWidget {
  const _ArtistLetterGroup({required this.entry});

  final ArtistIndexEntry entry;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (entry.letter.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
            child: Text(
              entry.letter,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 17,
              ).copyWith(color: AppColors.primaryOf(context)),
            ),
          ),
        ...entry.artists.map((SubsonicArtist artist) => ListTile(
              onTap: () => context.push('/artist/${artist.id}'),
              leading: SizedBox(
                width: 46,
                height: 46,
                child: ClipOval(
                  child: CoverImage(artworkId: artist.artworkId, size: 120, radius: 0),
                ),
              ),
              title: Text(artist.name, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text(pluralize(artist.albumCount ?? 0, 'album')),
              trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.textFaint),
            )),
      ],
    );
  }
}

class _FavoriteSongs extends StatelessWidget {
  const _FavoriteSongs({required this.songs});

  final List<SubsonicSong> songs;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: List<Widget>.generate(songs.length, (int index) {
        final SubsonicSong song = songs[index];
        return SongTile(
          song: song,
          showArtwork: true,
          trailing: IconButton(
            onPressed: () => showSongActions(context, song),
            icon: const Icon(Icons.more_vert_rounded, size: 18, color: AppColors.textMuted),
          ),
          onTap: () => sl<PlaybackService>().playSongs(songs, startIndex: index),
        );
      }),
    );
  }
}
