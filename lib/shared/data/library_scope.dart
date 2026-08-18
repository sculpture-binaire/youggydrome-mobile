import '../api/api_client.dart';
import '../models/search_result.dart';

/// Restreint les vues musicales à la bibliothèque « musique ».
///
/// Navidrome expose une seconde bibliothèque pour les livres audio ; sans filtre
/// sur `musicFolderId`, les chapitres remonteraient parmi les albums. Le BFF ne
/// tranche pas : la détection se fait sur le nom du dossier, comme dans le
/// client web (`wwwroot/js/state.js`).
class LibraryScope {
  LibraryScope(this._api);

  final ApiClient _api;

  bool _resolved = false;
  String? _musicFolderId;
  String? _audiobookFolderId;

  /// Identifiant de la bibliothèque musicale, ou `null` s'il n'y en a qu'une.
  Future<String?> musicFolderId() async {
    await _resolve();
    return _musicFolderId;
  }

  Future<String?> audiobookFolderId() async {
    await _resolve();
    return _audiobookFolderId;
  }

  Future<void> _resolve() async {
    if (_resolved) return;
    try {
      final List<MusicFolder> folders = await _api.musicFolders();
      final Iterable<MusicFolder> audiobooks =
          folders.where((MusicFolder f) => f.isAudiobookLibrary);
      final Iterable<MusicFolder> music =
          folders.where((MusicFolder f) => !f.isAudiobookLibrary);
      _audiobookFolderId = audiobooks.isEmpty ? null : audiobooks.first.id;
      // Un seul dossier musical : inutile de filtrer, on évite un paramètre en trop.
      _musicFolderId =
          (audiobooks.isEmpty || music.isEmpty) ? null : music.first.id;
      _resolved = true;
    } on ApiException {
      // Échec non bloquant : on repartira sans filtre, quitte à réessayer plus tard.
      _musicFolderId = null;
      _audiobookFolderId = null;
    }
  }

  void reset() {
    _resolved = false;
    _musicFolderId = null;
    _audiobookFolderId = null;
  }
}
