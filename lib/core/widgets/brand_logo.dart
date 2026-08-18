import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Logo YouggyDrome (marque seule : vinyle + Y), dessine en vectoriel et
/// RECOLORE en direct par la couleur d'accent du theme.
///
/// Remplace l'ancien `assets/images/logo.webp` (degrade violet fige). La
/// geometrie reprend `design/youggydrome-logo-foreground.svg`, mais le trace
/// utilise le degrade signature reactif accent -> secondaire : le logo suit
/// donc instantanement la couleur choisie dans les reglages, exactement comme
/// le reste de l'UI (boutons, barres de progression).
///
/// Lit l'accent via [AppColors.primaryOf] : le widget est abonne au [Theme]
/// reconstruit par l'`AccentController` et se repeint des que l'accent change.
class BrandLogo extends StatelessWidget {
  const BrandLogo({super.key, required this.size, this.opacity = 1.0});

  /// Cote du carre de rendu, en pixels logiques.
  final double size;

  /// Opacite globale (0..1), utile pour un repli de pochette attenue.
  final double opacity;

  @override
  Widget build(BuildContext context) {
    final Color accent = AppColors.primaryOf(context);
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _BrandLogoPainter(accent: accent, opacity: opacity),
      ),
    );
  }
}

class _BrandLogoPainter extends CustomPainter {
  _BrandLogoPainter({required this.accent, required this.opacity});

  final Color accent;
  final double opacity;
  // Boite englobante de la marque seule dans le repere source du SVG (512x512).
  static const Offset _markCenter = Offset(258.0, 266.5);
  static const double _markExtent = 371.0; // plus grande dimension de la marque
  static const Offset _disc = Offset(258.0, 211.0);

  /// Degrade signature (accent clairci -> accent -> secondaire) attenue par [a].
  Shader _grad(double a) {
    final double alpha = (a * opacity).clamp(0.0, 1.0);
    return ui.Gradient.linear(
      const Offset(90.0, 170.0),
      const Offset(426.0, 400.0),
      <Color>[
        Color.lerp(accent, Colors.white, 0.35)!.withValues(alpha: alpha),
        accent.withValues(alpha: alpha),
        AppColors.secondary.withValues(alpha: alpha),
      ],
      <double>[0.0, 0.5, 1.0],
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    // Centre la marque et la met a l'echelle pour remplir ~94% du carre.
    final double k = size.width * 0.94 / _markExtent;
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(k);
    canvas.translate(-_markCenter.dx, -_markCenter.dy);

    final Paint fill = Paint()..shader = _grad(1.0);
    final Paint ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 24
      ..shader = _grad(1.0);
    final Paint grooves = Paint()
      ..style = PaintingStyle.stroke
      ..shader = _grad(0.22);
    final Paint yStroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..shader = _grad(1.0);

    // Moyeu sombre : donne le relief du disque, fond transparent autour.
    canvas.drawCircle(
      _disc,
      118,
      Paint()..color = const Color(0xFF08091A).withValues(alpha: opacity),
    );

    // Anneau exterieur du vinyle.
    canvas.drawCircle(_disc, 118, ring);

    // Sillons discrets.
    canvas.drawCircle(_disc, 90, grooves..strokeWidth = 2.5);
    canvas.drawCircle(_disc, 74, grooves..strokeWidth = 2.0);
    canvas.drawCircle(_disc, 59, grooves..strokeWidth = 1.8);

    // Bouton lecture (triangle) au centre du disque.
    final Path play = Path()
      ..moveTo(245, 190)
      ..lineTo(280, 211)
      ..lineTo(245, 232)
      ..close();
    canvas.drawPath(play, fill);
    canvas.drawPath(
      play,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..strokeJoin = StrokeJoin.round
        ..shader = _grad(1.0),
    );

    // Le Y, par-dessus : deux branches + un fut plus epais.
    canvas.drawLine(const Offset(112, 245), const Offset(256, 341), yStroke..strokeWidth = 43);
    canvas.drawLine(const Offset(404, 245), const Offset(256, 341), yStroke..strokeWidth = 43);
    canvas.drawLine(const Offset(256, 330), const Offset(256, 424), yStroke..strokeWidth = 56);

    canvas.restore();
  }

  @override
  bool shouldRepaint(_BrandLogoPainter old) =>
      old.accent != accent || old.opacity != opacity;
}