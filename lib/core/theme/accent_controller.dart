import 'package:flutter/material.dart';

import '../../shared/api/api_client.dart';
import '../../shared/api/auth_store.dart';
import 'app_colors.dart';

/// Une entrée de la palette d'accents prédéfinie.
class AccentOption {
  const AccentOption(this.name, this.color);

  final String name;
  final Color color;
}

/// Palette proposée dans les réglages — teintes soutenues, lisibles avec du texte blanc.
const List<AccentOption> kAccentPalette = <AccentOption>[
  AccentOption('Violet', Color(0xFF8B5CF6)),
  AccentOption('Indigo', Color(0xFF4F5BFF)),
  AccentOption('Bleu', Color(0xFF2F7CFF)),
  AccentOption('Cyan', Color(0xFF0E9BB8)),
  AccentOption('Émeraude', Color(0xFF14A06A)),
  AccentOption('Vert', Color(0xFF3F9D2F)),
  AccentOption('Ambre', Color(0xFFD98A15)),
  AccentOption('Orange', Color(0xFFE5622E)),
  AccentOption('Rouge', Color(0xFFE23D54)),
  AccentOption('Rose', Color(0xFFE0468F)),
];

/// Convertit une couleur en chaîne hexadécimale `#RRGGBB`.
String colorToHex(Color color) {
  final int rgb = (color.toARGB32() & 0xFFFFFF);
  return '#${rgb.toRadixString(16).padLeft(6, '0')}';
}

/// Analyse une chaîne `#RRGGBB`, ou rend `null` si le format est invalide.
Color? hexToColor(String? hex) {
  if (hex == null) return null;
  final String value = hex.trim();
  if (!RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(value)) return null;
  return Color(0xFF000000 | int.parse(value.substring(1), radix: 16));
}

/// Source de vérité de la couleur d'accent : notifie l'UI (rebuild du [MaterialApp])
/// et persiste le choix en local (par appareil) puis par compte (API `/preferences`).
class AccentController extends ValueNotifier<Color> {
  AccentController({required AuthStore store, required ApiClient api})
      : _store = store,
        _api = api,
        super(AppColors.primary);

  final AuthStore _store;
  final ApiClient _api;

  /// Charge la couleur mémorisée localement (appelé avant `runApp`).
  Future<void> loadLocal() async {
    final Color? color = hexToColor(await _store.readAccent());
    if (color != null) _apply(color);
  }

  /// À la connexion : récupère la couleur du compte, ou y pousse le choix local.
  Future<void> syncFromServer() async {
    try {
      final Color? server = hexToColor(await _api.getAccentColor());
      if (server != null) {
        _apply(server);
        await _store.saveAccent(colorToHex(server));
      } else {
        await _api.setAccentColor(colorToHex(value));
      }
    } catch (_) {
      // Hors ligne ou non connecté : la couleur locale reste en place.
    }
  }

  /// Applique et persiste (local + compte) une nouvelle couleur choisie par l'utilisateur.
  Future<void> choose(Color color) async {
    _apply(color);
    final String hex = colorToHex(color);
    await _store.saveAccent(hex);
    try {
      await _api.setAccentColor(hex);
    } catch (_) {
      // Le choix reste local ; il sera resynchronisé au prochain changement ou à la reconnexion.
    }
  }

  void _apply(Color color) {
    AppColors.applyAccent(color);
    value = color; // notifie les auditeurs (rebuild du thème) si la couleur change
    notifyListeners(); // force le rafraîchissement même si la valeur est identique
  }
}
