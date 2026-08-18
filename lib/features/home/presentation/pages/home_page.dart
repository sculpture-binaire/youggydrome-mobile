import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/brand_logo.dart';
import '../../../../core/widgets/horizontal_carousel.dart';
import '../../../../core/widgets/media_cards.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../../shared/api/api_client.dart';
import '../../../../shared/audio/playback_service.dart';
import '../../../../shared/models/subsonic_album.dart';
import '../../../../shared/models/subsonic_song.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../data/home_repository.dart';
import '../bloc/home_cubit.dart';
import '../widgets/now_playing_card.dart';

/// Accueil : salutation, carte « En cours », carrousels et mixes.
class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<HomeCubit>(
      create: (BuildContext context) => HomeCubit(
        HomeRepository(api: sl<ApiClient>(), scope: sl()),
      )..load(),
      child: const _HomeView(),
    );
  }
}

class _HomeView extends StatelessWidget {
  const _HomeView();

  @override
  Widget build(BuildContext context) {
    final String username = context.select<AuthBloc, String>(
      (AuthBloc bloc) => bloc.state.username ?? '',
    );
    return BlocBuilder<HomeCubit, HomeState>(
      builder: (BuildContext context, HomeState state) {
        return RefreshIndicator(
          color: AppColors.primaryOf(context),
          backgroundColor: AppColors.surface,
          onRefresh: context.read<HomeCubit>().load,
          child: ListView(
            padding: const EdgeInsets.only(bottom: 28),
            children: <Widget>[
              const _HomeTopBar(),
              _Greeting(username: username),
              const NowPlayingCard(),
              if (state.status == SectionStatus.loading && state.isEmpty)
                const LoadingView(height: 220)
              else if (state.status == SectionStatus.failed)
                ErrorView(
                  message: state.errorMessage ?? 'Chargement impossible.',
                  onRetry: context.read<HomeCubit>().load,
                )
              else
                ..._sections(context, state),
            ],
          ),
        );
      },
    );
  }

  List<Widget> _sections(BuildContext context, HomeState state) {
    return <Widget>[
      if (state.newest.isNotEmpty)
        _AlbumSection(
          title: 'Récemment ajoutés',
          albums: state.newest,
          onSeeAll: () => context.go('/library'),
        ),
      if (state.recent.isNotEmpty)
        _AlbumSection(title: 'Écouté récemment', albums: state.recent),
      if (state.mixes.isNotEmpty) _MixSection(mixes: state.mixes),
    ];
  }
}

class _HomeTopBar extends StatelessWidget {
  const _HomeTopBar();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 12, 4),
      child: Row(
        children: <Widget>[
          const BrandLogo(size: 34),
          const SizedBox(width: 9),
          RichText(
            text: TextSpan(
              style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
              children: <InlineSpan>[
                TextSpan(text: 'Youggy', style: TextStyle(color: AppColors.primaryOf(context))),
                const TextSpan(text: 'Drome'),
              ],
            ),
          ),
          const Spacer(),
          IconButton(
            onPressed: () => context.go('/settings'),
            icon: const Icon(Icons.settings_outlined),
            tooltip: 'Réglages',
          ),
        ],
      ),
    );
  }
}

class _Greeting extends StatelessWidget {
  const _Greeting({required this.username});

  final String username;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          RichText(
            text: TextSpan(
              style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800),
              children: <InlineSpan>[
                const TextSpan(text: 'Bonjour '),
                TextSpan(text: username, style: TextStyle(color: AppColors.primaryOf(context))),
              ],
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Prêt pour un bon moment musical ?',
            style: TextStyle(color: AppColors.textMuted, fontSize: 14),
          ),
        ],
      ),
    );
  }
}

class _AlbumSection extends StatelessWidget {
  const _AlbumSection({required this.title, required this.albums, this.onSeeAll});

  final String title;
  final List<SubsonicAlbum> albums;
  final VoidCallback? onSeeAll;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SectionHeader(title: title, onSeeAll: onSeeAll),
        HorizontalCarousel(
          height: 218,
          itemCount: albums.length,
          itemBuilder: (BuildContext context, int index) {
            final SubsonicAlbum album = albums[index];
            return AlbumCard(
              album: album,
              onTap: () => context.push('/album/${album.id}'),
              onPlay: () => _playAlbum(context, album),
            );
          },
        ),
      ],
    );
  }

  /// Le bouton de lecture d'une carte doit charger les titres avant de jouer :
  /// les listes d'albums ne les embarquent pas.
  Future<void> _playAlbum(BuildContext context, SubsonicAlbum album) async {
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    try {
      final SubsonicAlbum detail = await sl<ApiClient>().album(album.id);
      await sl<PlaybackService>().playAlbum(detail);
    } on ApiException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
    }
  }
}

class _MixSection extends StatelessWidget {
  const _MixSection({required this.mixes});

  final List<HomeMix> mixes;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const SectionHeader(title: 'Vos mixes'),
        HorizontalCarousel(
          height: 150,
          itemCount: mixes.length,
          itemBuilder: (BuildContext context, int index) => _MixCard(mix: mixes[index]),
        ),
      ],
    );
  }
}

class _MixCard extends StatelessWidget {
  const _MixCard({required this.mix});

  final HomeMix mix;

  @override
  Widget build(BuildContext context) {
    final List<Color> colors =
        AppColors.mixGradients[mix.gradientIndex % AppColors.mixGradients.length];
    return SizedBox(
      width: 150,
      child: Material(
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        color: colors.first,
        child: InkWell(
          onTap: () => _play(context),
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: colors,
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Icon(
                  mix.genre == null ? Icons.auto_awesome_rounded : Icons.graphic_eq_rounded,
                  color: Colors.white.withValues(alpha: 0.85),
                  size: 30,
                ),
                const Spacer(),
                Text(
                  mix.label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
                const SizedBox(height: 2),
                Text(
                  mix.subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.82)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _play(BuildContext context) async {
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final HomeRepository repository = HomeRepository(api: sl<ApiClient>(), scope: sl());
    try {
      final List<SubsonicSong> songs = await repository.loadMix(mix);
      if (songs.isEmpty) {
        messenger.showSnackBar(const SnackBar(content: Text('Aucun titre dans ce mix.')));
        return;
      }
      await sl<PlaybackService>().playSongs(songs);
    } on ApiException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
    }
  }
}
