/// Formatage des durées et des compteurs affichés dans l'interface.
library;

/// `mm:ss`, ou `h:mm:ss` au-delà d'une heure (durées d'album, de playlist).
String formatDuration(Duration duration) {
  final int totalSeconds = duration.inSeconds.abs();
  final int hours = totalSeconds ~/ 3600;
  final int minutes = (totalSeconds % 3600) ~/ 60;
  final int seconds = totalSeconds % 60;
  final String ss = seconds.toString().padLeft(2, '0');
  if (hours > 0) return '$hours:${minutes.toString().padLeft(2, '0')}:$ss';
  return '$minutes:$ss';
}

/// Durée exprimée en secondes par l'API Subsonic.
String formatSeconds(int? seconds) {
  if (seconds == null || seconds <= 0) return '--:--';
  return formatDuration(Duration(seconds: seconds));
}

/// Accord d'un compteur : `1 titre` / `12 titres`.
String pluralize(int count, String singular, [String? plural]) {
  final String word = count > 1 ? (plural ?? '${singular}s') : singular;
  return '${formatCount(count)} $word';
}

/// Séparateur de milliers à la française (espace insécable fine).
String formatCount(int value) {
  final String digits = value.abs().toString();
  final StringBuffer buffer = StringBuffer(value < 0 ? '-' : '');
  for (int i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(' ');
    buffer.write(digits[i]);
  }
  return buffer.toString();
}
