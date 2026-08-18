import 'dart:async';

import 'package:audio_service/audio_service.dart';

import '../api/api_client.dart';
import '../models/search_result.dart';
import 'playback_service.dart';
import 'youggy_audio_handler.dart';

/// Synchronise la file d'attente avec le serveur (partagée avec le client web).
///
/// L'écriture est débouncée et jamais bloquante ; la restauration précharge la
/// file en pause à la position sauvegardée pour ne pas démarrer une lecture
/// surprise au lancement de l'application.
class QueueSyncService {
  QueueSyncService({
    required ApiClient api,
    required YouggyAudioHandler handler,
    required PlaybackService playback,
  })  : _api = api,
        _handler = handler,
        _playback = playback;

  static const Duration debounce = Duration(seconds: 3);
  static const Duration heartbeat = Duration(seconds: 30);

  final ApiClient _api;
  final YouggyAudioHandler _handler;
  final PlaybackService _playback;

  StreamSubscription<MediaItem?>? _trackSub;
  StreamSubscription<bool>? _playingSub;
  Timer? _debounceTimer;
  Timer? _heartbeatTimer;

  void start() {
    _trackSub = _handler.trackChanges.listen((MediaItem? _) => schedulePush());
    _playingSub = _handler.player.playingStream.listen(_onPlayingChanged);
  }

  void _onPlayingChanged(bool playing) {
    schedulePush();
    _heartbeatTimer?.cancel();
    if (playing) _heartbeatTimer = Timer.periodic(heartbeat, (Timer _) => pushNow());
  }

  /// Reporte l'écriture pour absorber les rafales (skips successifs).
  void schedulePush() {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(debounce, pushNow);
  }

  /// Écrit la file courante. Les erreurs réseau sont ignorées volontairement.
  Future<void> pushNow() async {
    final List<String> ids = _playback.queueSongIds;
    if (ids.isEmpty) return;
    try {
      await _api.saveQueue(
        ids: ids,
        current: _playback.currentSongId,
        positionMs: _handler.position.inMilliseconds,
      );
    } on ApiException {
      return;
    }
  }

  /// Recharge la file sauvegardée. Renvoie `true` si une file a été restaurée.
  Future<bool> restore() async {
    try {
      final RemoteQueue remote = await _api.queue();
      if (remote.isEmpty) return false;
      await _playback.restoreQueue(
        remote.songs,
        startIndex: remote.currentIndex,
        position: Duration(milliseconds: remote.positionMs),
      );
      return true;
    } on ApiException {
      return false;
    }
  }

  Future<void> dispose() async {
    _debounceTimer?.cancel();
    _heartbeatTimer?.cancel();
    await _trackSub?.cancel();
    await _playingSub?.cancel();
  }
}
