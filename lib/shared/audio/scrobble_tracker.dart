import 'dart:async';

import 'package:audio_service/audio_service.dart';

import '../api/api_client.dart';

/// Alimente les compteurs Navidrome (« Écouté récemment », titres populaires).
///
/// Deux signaux distincts : `submission=false` annonce la piste dès qu'elle
/// démarre, `submission=true` la comptabilise une seule fois passé le seuil
/// d'écoute usuel (moitié du titre, plafonné à 4 minutes).
///
/// Le suivi ne dépend que de deux flux, ce qui le rend testable sans lecteur.
class ScrobbleTracker {
  ScrobbleTracker({
    required ApiClient api,
    required Stream<MediaItem?> trackChanges,
    required Stream<Duration> positions,
  })  : _api = api,
        _trackChanges = trackChanges,
        _positions = positions;

  static const Duration submissionCap = Duration(minutes: 4);

  final ApiClient _api;
  final Stream<MediaItem?> _trackChanges;
  final Stream<Duration> _positions;

  StreamSubscription<MediaItem?>? _trackSub;
  StreamSubscription<Duration>? _positionSub;

  String? _currentSongId;
  Duration? _currentDuration;
  bool _submitted = false;

  void start() {
    _trackSub = _trackChanges.listen(_onTrackChanged);
    _positionSub = _positions.listen(_onPosition);
  }

  void _onTrackChanged(MediaItem? item) {
    final String? songId = item?.extras?['songId'] as String?;
    if (songId == _currentSongId) return;
    _currentSongId = songId;
    _currentDuration = item?.duration;
    _submitted = false;
    if (songId != null) _fire(songId, submission: false);
  }

  void _onPosition(Duration position) {
    final String? songId = _currentSongId;
    if (songId == null || _submitted) return;
    if (position < _threshold) return;
    _submitted = true;
    _fire(songId, submission: true);
  }

  /// Seuil de comptabilisation ; sans durée connue, on retient le plafond.
  Duration get _threshold {
    final Duration? total = _currentDuration;
    if (total == null || total == Duration.zero) return submissionCap;
    final Duration half = Duration(milliseconds: total.inMilliseconds ~/ 2);
    return half < submissionCap ? half : submissionCap;
  }

  /// Le scrobble ne doit jamais casser la lecture : échec silencieux.
  Future<void> _fire(String songId, {required bool submission}) async {
    try {
      await _api.scrobble(songId, submission: submission);
    } on ApiException {
      return;
    }
  }

  Future<void> dispose() async {
    await _trackSub?.cancel();
    await _positionSub?.cancel();
  }
}
