import 'package:flutter/material.dart';

/// Palette YouggyDrome : fond très sombre bleuté, dégradé signature accent → bleu.
/// Reprise des maquettes mobiles et de `design/maquette-youggydrome.html`.
///
/// La couleur d'accent [primary] est modifiable à chaud (sélecteur de thème) via
/// [applyAccent] ; les widgets se rafraîchissent lorsque le [MaterialApp] est
/// reconstruit par l'`AccentController`.
abstract final class AppColors {
  static const Color background = Color(0xFF0A0A14);
  static const Color backgroundDeep = Color(0xFF06060E);
  static const Color surface = Color(0xFF131322);
  static const Color surfaceHigh = Color(0xFF1A1A2E);
  static const Color border = Color(0x14FFFFFF);
  static const Color borderStrong = Color(0x24FFFFFF);

  /// Violet historique de YouggyDrome (couleur d'accent par défaut).
  static const Color defaultPrimary = Color(0xFF8B5CF6);

  /// Couleur d'accent courante — non `const` : remplacée par [applyAccent].
  static Color primary = defaultPrimary;
  static const Color secondary = Color(0xFF3B82F6);
  static const Color accent = Color(0xFFEC4899);

  static const Color text = Color(0xFFF8F9FF);
  static const Color textMuted = Color(0xFF8B95A8);
  static const Color textFaint = Color(0xFF5B6478);

  static const Color danger = Color(0xFFF43F5E);

  /// Applique une nouvelle couleur d'accent (utilisée par l'`AccentController`).
  static void applyAccent(Color color) {
    primary = color;
  }

  /// Couleur d'accent RÉACTIVE : à lire dans un `build()`.
  ///
  /// Lit la couleur depuis le [ColorScheme] reconstruit du thème, ce qui abonne
  /// le widget appelant au [Theme] : il se reconstruit donc immédiatement quand
  /// l'accent change (à préférer partout à la lecture directe de [primary], qui
  /// ne déclenche aucun rebuild).
  static Color primaryOf(BuildContext context) =>
      Theme.of(context).colorScheme.primary;

  /// Dégradé signature (boutons d'action, barres de progression, logo).
  ///
  /// Version statique conservée pour les rares contextes sans `BuildContext`
  /// (ex. peintres) ; dans un `build()`, préférer [brandGradientOf].
  static LinearGradient get brandGradient => LinearGradient(
        colors: <Color>[primary, secondary],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );

  static LinearGradient get brandGradientH => LinearGradient(
        colors: <Color>[primary, secondary],
      );

  /// Dégradé signature RÉACTIF (accent → secondaire) : à utiliser dans un `build()`.
  static LinearGradient brandGradientOf(BuildContext context) => LinearGradient(
        colors: <Color>[primaryOf(context), secondary],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );

  /// Variante horizontale RÉACTIVE du dégradé signature.
  static LinearGradient brandGradientHOf(BuildContext context) => LinearGradient(
        colors: <Color>[primaryOf(context), secondary],
      );

  /// Voile appliqué au-dessus des visuels pleine largeur (bandeau artiste).
  static const LinearGradient scrimGradient = LinearGradient(
    colors: <Color>[Color(0x00000000), Color(0xCC0A0A14), Color(0xFF0A0A14)],
    stops: <double>[0.0, 0.65, 1.0],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );

  /// Dégradés décoratifs des cartes « Vos mixes », dans l'ordre des maquettes.
  static const List<List<Color>> mixGradients = <List<Color>>[
    <Color>[Color(0xFF088F9D), Color(0xFF16516C)],
    <Color>[Color(0xFFA92D36), Color(0xFF4B1D27)],
    <Color>[Color(0xFF8B32DA), Color(0xFF422277)],
    <Color>[Color(0xFF337B38), Color(0xFF17552D)],
    <Color>[Color(0xFF3155A2), Color(0xFF172D65)],
    <Color>[Color(0xFF9D216C), Color(0xFF4A1745)],
  ];

  /// Halo néon utilisé sur les éléments actifs (pochette en lecture, bouton play).
  static List<BoxShadow> glow({Color? color, double blur = 24}) {
    final Color halo = color ?? primary;
    return <BoxShadow>[
      BoxShadow(color: halo.withValues(alpha: 0.38), blurRadius: blur, spreadRadius: 1),
    ];
  }

  /// Halo néon RÉACTIF : par défaut la couleur d'accent du thème reconstruit.
  static List<BoxShadow> glowOf(BuildContext context, {Color? color, double blur = 24}) {
    final Color halo = color ?? primaryOf(context);
    return <BoxShadow>[
      BoxShadow(color: halo.withValues(alpha: 0.38), blurRadius: blur, spreadRadius: 1),
    ];
  }
}
