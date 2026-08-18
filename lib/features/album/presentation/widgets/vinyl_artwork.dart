import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/cover_image.dart';

/// Pochette d'album avec le disque vinyle qui dépasse sur la droite,
/// signature visuelle de la maquette de détail d'album.
class VinylArtwork extends StatelessWidget {
  const VinylArtwork({super.key, required this.artworkId, this.side = 240});

  final String? artworkId;
  final double side;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: side * 1.32,
      height: side,
      child: Stack(
        alignment: Alignment.centerLeft,
        children: <Widget>[
          Positioned(
            right: 0,
            child: SizedBox(
              width: side * 0.94,
              height: side * 0.94,
              child: const _VinylDisc(),
            ),
          ),
          Container(
            width: side,
            height: side,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.55),
                  blurRadius: 26,
                  offset: const Offset(0, 10),
                ),
              ],
              border: Border.all(color: AppColors.borderStrong),
            ),
            child: CoverImage(artworkId: artworkId, size: 800, radius: 15),
          ),
        ],
      ),
    );
  }
}

class _VinylDisc extends StatelessWidget {
  const _VinylDisc();

  @override
  Widget build(BuildContext context) {
    // Lecture via le thème : abonne le disque à l'accent, donc le liseré néon
    // se repeint immédiatement quand la couleur d'accent change.
    return CustomPaint(painter: _VinylPainter(accent: AppColors.primaryOf(context)));
  }
}

class _VinylPainter extends CustomPainter {
  _VinylPainter({required this.accent});

  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = size.center(Offset.zero);
    final double radius = size.shortestSide / 2;

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = const LinearGradient(
          colors: <Color>[Color(0xFF241B44), Color(0xFF0D1330)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );

    // Sillons du vinyle.
    final Paint groove = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = Colors.white.withValues(alpha: 0.06);
    for (double r = radius * 0.32; r < radius; r += radius * 0.062) {
      canvas.drawCircle(center, r, groove);
    }

    // Liseré néon extérieur et étiquette centrale.
    canvas.drawCircle(
      center,
      radius - 1,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..shader = LinearGradient(
          colors: <Color>[accent, AppColors.secondary],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );
    canvas.drawCircle(
      center,
      radius * 0.26,
      Paint()..color = accent.withValues(alpha: 0.55),
    );
    canvas.drawCircle(center, radius * 0.06, Paint()..color = AppColors.background);
  }

  @override
  bool shouldRepaint(covariant _VinylPainter oldDelegate) =>
      oldDelegate.accent != accent;
}
