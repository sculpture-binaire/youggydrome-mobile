import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../shared/api/api_client.dart';
import '../di/injection.dart';
import '../theme/app_colors.dart';
import 'brand_logo.dart';

/// Pochette proxifiée par le BFF, avec cache disque et repli logo.
///
/// La clé de cache est dérivée de l'identifiant, jamais de l'URL : celle-ci
/// contient le jeton de session et changerait à chaque reconnexion, ce qui
/// invaliderait tout le cache.
class CoverImage extends StatelessWidget {
  const CoverImage({
    super.key,
    required this.artworkId,
    this.size = 300,
    this.radius = 14,
    this.fit = BoxFit.cover,
  });

  final String? artworkId;
  final int size;
  final double radius;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final String? id = artworkId;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: id == null || id.isEmpty
          ? const _CoverFallback()
          : CachedNetworkImage(
              imageUrl: sl<ApiClient>().coverArtUrl(id, size: size),
              cacheKey: 'cover-$id-$size',
              fit: fit,
              fadeInDuration: const Duration(milliseconds: 180),
              placeholder: (BuildContext context, String url) => const _CoverPlaceholder(),
              errorWidget: (BuildContext context, String url, Object error) =>
                  const _CoverFallback(),
            ),
    );
  }
}

class _CoverPlaceholder extends StatelessWidget {
  const _CoverPlaceholder();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(color: AppColors.surfaceHigh),
      child: SizedBox.expand(),
    );
  }
}

class _CoverFallback extends StatelessWidget {
  const _CoverFallback();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: <Color>[AppColors.surfaceHigh, AppColors.surface],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: const Center(child: BrandLogo(size: 44, opacity: 0.55)),
    );
  }
}
