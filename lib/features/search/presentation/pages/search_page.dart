import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/filter_chips.dart';
import '../../../../core/widgets/horizontal_carousel.dart';
import '../../../../core/widgets/media_cards.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../../core/widgets/song_action_sheet.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../../shared/api/api_client.dart';
import '../../../../shared/audio/playback_service.dart';
import '../../../../shared/data/library_scope.dart';
import '../../../../shared/models/search_result.dart';
import '../../../../shared/models/subsonic_album.dart';
import '../../../../shared/models/subsonic_artist.dart';
import '../../../../shared/models/subsonic_playlist.dart';
import '../../../../shared/models/subsonic_song.dart';
import '../bloc/search_bloc.dart';

/// Recherche : barre de saisie, chips de filtre, tendances et suggestions.
class SearchPage extends StatelessWidget {
  const SearchPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<SearchBloc>(
      create: (BuildContext context) =>
          SearchBloc(api: sl<ApiClient>(), scope: sl<LibraryScope>())
            ..add(const SearchSuggestionsRequested()),
      child: const _SearchView(),
    );
  }
}

class _SearchView extends StatefulWidget {
  const _SearchView();

  @override
  State<_SearchView> createState() => _SearchViewState();
}

class _SearchViewState extends State<_SearchView> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  static const List<FilterChipOption<SearchFilter>> _filters =
      <FilterChipOption<SearchFilter>>[
    FilterChipOption<SearchFilter>(
        value: SearchFilter.all, label: 'Tout', icon: Icons.apps_rounded),
    FilterChipOption<SearchFilter>(
        value: SearchFilter.albums, label: 'Albums', icon: Icons.album_rounded),
    FilterChipOption<SearchFilter>(
        value: SearchFilter.artists, label: 'Artistes', icon: Icons.person_rounded),
    FilterChipOption<SearchFilter>(
        value: SearchFilter.songs, label: 'Titres', icon: Icons.music_note_rounded),
    FilterChipOption<SearchFilter>(
        value: SearchFilter.playlists, label: 'Playlists', icon: Icons.queue_music_rounded),
    FilterChipOption<SearchFilter>(
        value: SearchFilter.genres, label: 'Genres', icon: Icons.local_offer_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SearchBloc, SearchState>(
      builder: (BuildContext context, SearchState state) {
        return ListView(
          padding: const EdgeInsets.only(bottom: 28),
          children: <Widget>[
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 6),
              child: TwoToneTitle(first: 'Recher', second: 'che'),
            ),
            _SearchField(controller: _controller),
            const SizedBox(height: 14),
            FilterChipsBar<SearchFilter>(
              options: _filters,
              selected: state.filter,
              onSelected: (SearchFilter filter) =>
                  context.read<SearchBloc>().add(SearchFilterChanged(filter)),
            ),
            const SizedBox(height: 6),
            if (state.hasQuery) ..._results(context, state) else ..._suggestions(context, state),
          ],
        );
      },
    );
  }

  List<Widget> _suggestions(BuildContext context, SearchState state) {
    return <Widget>[
      if (state.trending.isNotEmpty) ...<Widget>[
        const SectionHeader(title: 'Tendances', leadingIcon: Icons.trending_up_rounded),
        _albumRow(context, state.trending),
      ],
      if (state.discovery.isNotEmpty) ...<Widget>[
        const SectionHeader(title: 'Suggestions pour vous', leadingIcon: Icons.star_rounded),
        _albumRow(context, state.discovery),
      ],
      if (state.genres.isNotEmpty) ...<Widget>[
        const SectionHeader(title: 'Genres', leadingIcon: Icons.local_offer_rounded),
        _GenreWrap(genres: state.genres),
      ],
      if (state.trending.isEmpty && state.discovery.isEmpty && state.genres.isEmpty)
        const LoadingView(height: 200),
    ];
  }

  Widget _albumRow(BuildContext context, List<SubsonicAlbum> albums) {
    return HorizontalCarousel(
      height: 218,
      itemCount: albums.length,
      itemBuilder: (BuildContext context, int index) => AlbumCard(
        album: albums[index],
        onTap: () => context.push('/album/${albums[index].id}'),
      ),
    );
  }

  List<Widget> _results(BuildContext context, SearchState state) {
    if (state.status == SearchStatus.searching && !state.hasResults) {
      return const <Widget>[LoadingView(height: 200)];
    }
    if (state.status == SearchStatus.failed) {
      return <Widget>[
        ErrorView(
          message: state.errorMessage ?? 'Recherche impossible.',
          onRetry: () => context.read<SearchBloc>().add(SearchQueryChanged(state.query)),
        ),
      ];
    }
    final List<Widget> sections = <Widget>[
      if (state.shows(SearchFilter.artists) && state.results.artists.isNotEmpty)
        _ArtistResults(artists: state.results.artists),
      if (state.shows(SearchFilter.albums) && state.results.albums.isNotEmpty) ...<Widget>[
        const SectionHeader(title: 'Albums'),
        _albumRow(context, state.results.albums),
      ],
      if (state.shows(SearchFilter.playlists) && state.playlists.isNotEmpty)
        _PlaylistResults(playlists: state.playlists),
      if (state.shows(SearchFilter.genres) && state.genres.isNotEmpty) ...<Widget>[
        const SectionHeader(title: 'Genres'),
        _GenreWrap(genres: _filterGenres(state)),
      ],
      if (state.shows(SearchFilter.songs) && state.results.songs.isNotEmpty)
        _SongResults(songs: state.results.songs),
    ];
    if (sections.isEmpty) {
      return <Widget>[
        EmptyView(
          message: 'Aucun résultat pour « ${state.query} ».',
          icon: Icons.search_off_rounded,
        ),
      ];
    }
    return sections;
  }

  List<SubsonicGenre> _filterGenres(SearchState state) {
    final String needle = state.query.toLowerCase();
    return state.genres
        .where((SubsonicGenre g) => g.value.toLowerCase().contains(needle))
        .toList(growable: false);
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: ValueListenableBuilder<TextEditingValue>(
        valueListenable: controller,
        builder: (BuildContext context, TextEditingValue value, Widget? child) {
          return TextField(
            controller: controller,
            textInputAction: TextInputAction.search,
            onChanged: (String text) =>
                context.read<SearchBloc>().add(SearchQueryChanged(text)),
            decoration: InputDecoration(
              hintText: 'Artiste, album, titre…',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: value.text.isEmpty
                  ? null
                  : IconButton(
                      onPressed: () {
                        controller.clear();
                        context.read<SearchBloc>().add(const SearchCleared());
                      },
                      icon: const Icon(Icons.close_rounded),
                    ),
            ),
          );
        },
      ),
    );
  }
}

class _ArtistResults extends StatelessWidget {
  const _ArtistResults({required this.artists});

  final List<SubsonicArtist> artists;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const SectionHeader(title: 'Artistes'),
        HorizontalCarousel(
          height: 176,
          itemCount: artists.length,
          itemBuilder: (BuildContext context, int index) => ArtistCard(
            artist: artists[index],
            onTap: () => context.push('/artist/${artists[index].id}'),
          ),
        ),
      ],
    );
  }
}

class _PlaylistResults extends StatelessWidget {
  const _PlaylistResults({required this.playlists});

  final List<SubsonicPlaylist> playlists;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const SectionHeader(title: 'Playlists'),
        HorizontalCarousel(
          height: 196,
          itemCount: playlists.length,
          itemBuilder: (BuildContext context, int index) => PlaylistCard(
            playlist: playlists[index],
            gradientIndex: index,
            onTap: () => context.push('/playlist/${playlists[index].id}'),
          ),
        ),
      ],
    );
  }
}

class _SongResults extends StatelessWidget {
  const _SongResults({required this.songs});

  final List<SubsonicSong> songs;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const SectionHeader(title: 'Titres'),
        ...List<Widget>.generate(songs.length, (int index) {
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
      ],
    );
  }
}

/// Genres cliquables : la lecture démarre directement sur le genre choisi.
class _GenreWrap extends StatelessWidget {
  const _GenreWrap({required this.genres});

  final List<SubsonicGenre> genres;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: genres
            .map((SubsonicGenre genre) => ActionChip(
                  label: Text('${genre.value} · ${genre.songCount}'),
                  backgroundColor: AppColors.surface,
                  side: const BorderSide(color: AppColors.border),
                  labelStyle: const TextStyle(fontSize: 13),
                  onPressed: () => _playGenre(context, genre),
                ))
            .toList(growable: false),
      ),
    );
  }

  Future<void> _playGenre(BuildContext context, SubsonicGenre genre) async {
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    try {
      final List<SubsonicSong> songs = await sl<ApiClient>().songsByGenre(
        genre.value,
        count: 60,
        musicFolderId: await sl<LibraryScope>().musicFolderId(),
      );
      if (songs.isEmpty) {
        messenger.showSnackBar(const SnackBar(content: Text('Aucun titre dans ce genre.')));
        return;
      }
      await sl<PlaybackService>().shuffleSongs(songs);
    } on ApiException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
    }
  }
}
