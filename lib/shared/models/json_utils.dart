/// Helpers de désérialisation tolérants au protocole Subsonic.
///
/// Navidrome (comme tous les serveurs Subsonic) omet les tableaux vides et
/// sérialise parfois un objet unique au lieu d'un tableau d'un élément. Les
/// nombres arrivent tantôt en `int`, tantôt en chaîne. Tous les `fromJson` de
/// l'application passent par ces fonctions.
library;

/// Normalise une valeur JSON en liste d'objets : `null` → `[]`, objet → `[objet]`.
List<Map<String, dynamic>> asMapList(dynamic value) {
  if (value == null) return const <Map<String, dynamic>>[];
  if (value is Map<String, dynamic>) return <Map<String, dynamic>>[value];
  if (value is Map) return <Map<String, dynamic>>[Map<String, dynamic>.from(value)];
  if (value is List) {
    return value
        .whereType<Map<dynamic, dynamic>>()
        .map((Map<dynamic, dynamic> e) => Map<String, dynamic>.from(e))
        .toList(growable: false);
  }
  return const <Map<String, dynamic>>[];
}

/// Extrait la sous-map `key` de `json`, ou une map vide si absente/non-objet.
Map<String, dynamic> asMap(dynamic value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return Map<String, dynamic>.from(value);
  return const <String, dynamic>{};
}

String? asString(dynamic value) {
  if (value == null) return null;
  if (value is String) return value.isEmpty ? null : value;
  return value.toString();
}

/// Chaîne obligatoire : renvoie `fallback` plutôt que de lever, pour ne jamais
/// perdre une liste entière à cause d'un élément incomplet.
String asRequiredString(dynamic value, {String fallback = ''}) {
  return asString(value) ?? fallback;
}

int? asInt(dynamic value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is double) return value.round();
  if (value is String) return int.tryParse(value) ?? double.tryParse(value)?.round();
  return null;
}

bool asBool(dynamic value) {
  if (value is bool) return value;
  if (value is String) return value.toLowerCase() == 'true';
  if (value is num) return value != 0;
  return false;
}

DateTime? asDateTime(dynamic value) {
  final String? raw = asString(value);
  if (raw == null) return null;
  return DateTime.tryParse(raw);
}

/// Une valeur non nulle sur les champs `starred*` de Subsonic signifie « aimé ».
bool asStarred(dynamic value) => value != null && value != false && value != '';
