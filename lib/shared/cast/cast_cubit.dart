import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../api/api_client.dart';
import '../audio/youggy_audio_handler.dart';
import 'cast_models.dart';
import 'cast_service.dart';

/// Etat expose a l'interface pour la sortie Cast.
class CastState extends Equatable {
  const CastState({
    this.supported = false,
    this.connection = CastConnection.unavailable,
    this.deviceName,
    this.devices = const <CastDevice>[],
    this.remotePlaying = false,
    this.remotePosition = Duration.zero,
    this.remoteDuration = Duration.zero,
    this.errorMessage,
  });

  /// Cast utilisable sur cet appareil (Android + services Google Play).
  final bool supported;
  final CastConnection connection;
  final String? deviceName;
  final List<CastDevice> devices;
  final bool remotePlaying;
  final Duration remotePosition;
  final Duration remoteDuration;

  /// Echec de diffusion a signaler une fois a l'utilisateur.
  final String? errorMessage;

  bool get isConnected => connection == CastConnection.connected;
  bool get isAvailable => connection != CastConnection.unavailable;

  CastState copyWith({
    bool? supported,
    CastConnection? connection,
    String? deviceName,
    bool clearDevice = false,
    List<CastDevice>? devices,
    bool? remotePlaying,
    Duration? remotePosition,
    Duration? remoteDuration,
    String? errorMessage,
    bool clearError = false,
  }) {
    return CastState(
      supported: supported ?? this.supported,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      connection: connection ?? this.connection,
      deviceName: clearDevice ? null : (deviceName ?? this.deviceName),
      devices: devices ?? this.devices,
      remotePlaying: remotePlaying ?? this.remotePlaying,
      remotePosition: remotePosition ?? this.remotePosition,
      remoteDuration: remoteDuration ?? this.remoteDuration,
    );
  }

  @override
  List<Object?> get props => <Object?>[
    supported,
    connection,
    deviceName,
    devices,
    remotePlaying,
    remotePosition,
    remoteDuration,
    errorMessage,
  ];
}

/// Orchestrateur de la sortie Cast : bascule lecture locale (just_audio) vers un
/// recepteur Cast et retour. Quand on caste, le cubit se branche comme
/// [RemotePlaybackTarget] du handler : celui-ci cesse alors de produire du son
/// et lui relaie toutes les commandes de transport (interface, notification
/// systeme, boutons de casque). A la deconnexion, on reprend en local a la
/// position laissee par le recepteur.
class CastCubit extends Cubit<CastState> implements RemotePlaybackTarget {
  CastCubit({
    required CastService service,
    required YouggyAudioHandler handler,
    required ApiClient api,
  }) : _service = service,
       _handler = handler,
       _api = api,
       super(const CastState()) {
    _bootstrap();
  }

  final CastService _service;
  final YouggyAudioHandler _handler;
  final ApiClient _api;

  StreamSubscription<Map<String, dynamic>>? _eventsSub;
  StreamSubscription<List<MediaItem>>? _queueSub;
  String _castedSignature = '';
  String? _castedSongId;

  Future<void> _bootstrap() async {
    if (!_service.isSupported) return;
    _eventsSub = _service.events().listen(_onEvent);
    _queueSub = _handler.queue.listen(_onQueueChanged);
    // `supported` ouvre l'accès au sélecteur avant toute découverte : sans lui,
    // le bouton Cast resterait caché tant qu'aucun appareil ne s'est annoncé et
    // la recherche active ne pourrait jamais être déclenchée.
    final bool ready = await _service.initialize();
    if (ready && !isClosed) emit(state.copyWith(supported: true));
  }

  // --------------------------------------------------------------- evenements

  void _onEvent(Map<String, dynamic> event) {
    switch (event['type']) {
      case 'availability':
        final bool available = event['available'] == true;
        if (!state.isConnected) {
          emit(
            state.copyWith(
              connection: available
                  ? CastConnection.available
                  : CastConnection.unavailable,
            ),
          );
        }
        break;
      case 'routes':
        emit(state.copyWith(devices: CastService.parseRoutes(event['routes'])));
        break;
      case 'connected':
        _onConnected(
          (event['deviceName'] ?? 'Chromecast').toString(),
          volume: (event['volume'] as num?)?.toDouble(),
        );
        break;
      case 'volume':
        final dynamic volume = event['volume'];
        if (state.isConnected && volume is num) {
          _handler.publishRemoteVolume(volume.toDouble());
        }
        break;
      case 'disconnected':
        _onDisconnected(
          _asInt(event['positionMs']),
          (event['contentId'] ?? '').toString(),
        );
        break;
      case 'media':
        if (!state.isConnected) break;
        final String songId = (event['contentId'] ?? '').toString();
        if (_handler.queue.value.any(
          (MediaItem item) => item.extras?['songId'] == songId,
        )) {
          _castedSongId = songId;
        }
        emit(
          state.copyWith(
            remotePlaying: event['isPlaying'] == true,
            remotePosition: Duration(milliseconds: _asInt(event['positionMs'])),
            remoteDuration: Duration(milliseconds: _asInt(event['durationMs'])),
          ),
        );
        _publishRemoteState(songId: songId);
        break;
      case 'progress':
        final int dur = _asInt(event['durationMs']);
        emit(
          state.copyWith(
            remotePosition: Duration(milliseconds: _asInt(event['positionMs'])),
            remoteDuration: dur > 0 ? Duration(milliseconds: dur) : null,
          ),
        );
        _publishRemoteState();
        break;
      default:
        break;
    }
  }

  // ----------------------------------------------------------------- bascule

  Future<void> _onConnected(String deviceName, {double? volume}) async {
    final Duration localPos = _handler.position;
    final List<MediaItem> queue = _handler.queue.value;
    final int localIndex = _currentQueueIndex(queue);
    // Couper le son local AVANT tout : tant que le handler n'a pas sa cible, un
    // « Ecouter » lance entre-temps demarrerait la lecture sur le telephone.
    await _handler.setRemoteTarget(this);
    if (volume != null) _handler.publishRemoteVolume(volume);
    emit(
      state.copyWith(
        connection: CastConnection.connected,
        deviceName: deviceName,
        clearError: true,
      ),
    );
    await _tryCast(startIndex: localIndex, startAtMs: localPos.inMilliseconds);
  }

  Future<void> _onDisconnected(int positionMs, String contentId) async {
    _castedSignature = '';
    _castedSongId = null;
    await _handler.setRemoteTarget(null);
    emit(
      state.copyWith(
        connection: CastConnection.available,
        clearDevice: true,
        clearError: true,
        remotePlaying: false,
        remotePosition: Duration.zero,
        remoteDuration: Duration.zero,
      ),
    );
    final List<MediaItem> queue = _handler.queue.value;
    if (queue.isEmpty) return;
    int index = _currentQueueIndex(queue);
    if (contentId.isNotEmpty) {
      final int found = queue.indexWhere(
        (MediaItem it) => it.extras?['songId'] == contentId,
      );
      if (found >= 0) index = found;
    }
    try {
      await _handler.skipToQueueItem(index);
      await _handler.seek(Duration(milliseconds: positionMs));
    } catch (_) {}
  }

  void _onQueueChanged(List<MediaItem> queue) {
    if (state.connection != CastConnection.connected) return;
    if (queue.isEmpty) {
      _castedSignature = '';
      _castedSongId = null;
      _service.stop();
      return;
    }
    final String signature = _signatureOf(queue);
    // Nouvelle selection pendant le cast : on la renvoie au recepteur. Reprendre
    // a la position distante quand le titre courant ne change pas (cas d'un
    // simple ajout a la file), sinon repartir du debut du nouveau titre.
    final int index = _currentQueueIndex(queue);
    final String? songId = queue[index].extras?['songId'] as String?;
    // Un clic sur un autre titre du même album conserve la même file, mais
    // constitue bien une nouvelle demande de lecture.
    if (signature == _castedSignature && songId == _castedSongId) return;
    final int startAtMs = songId != null && songId == _castedSongId
        ? state.remotePosition.inMilliseconds
        : 0;
    _tryCast(startIndex: index, startAtMs: startAtMs);
  }

  /// Position du titre courant dans [queue].
  ///
  /// `mediaItem` est mis a jour de facon synchrone par `loadQueue`, alors que
  /// `player.currentIndex` ne l'est qu'une fois les sources chargees : se fier
  /// au lecteur ici casterait le morceau precedent.
  int _currentQueueIndex(List<MediaItem> queue) {
    final String? songId =
        _handler.mediaItem.value?.extras?['songId'] as String?;
    if (songId == null) return 0;
    final int found = queue.indexWhere(
      (MediaItem it) => it.extras?['songId'] == songId,
    );
    return found < 0 ? 0 : found;
  }

  /// Envoie la file au recepteur en signalant l'echec a l'interface : sans son
  /// retour, une diffusion qui echoue laisse l'application muette (le lecteur
  /// local est deliberement coupe) sans rien afficher.
  Future<void> _tryCast({
    required int startIndex,
    required int startAtMs,
  }) async {
    try {
      await _castCurrentQueue(startIndex: startIndex, startAtMs: startAtMs);
    } catch (_) {
      if (!isClosed) {
        emit(
          state.copyWith(
            errorMessage:
                'Diffusion impossible : le récepteur n’a pas pu charger le flux.',
          ),
        );
      }
    }
  }

  Future<void> _castCurrentQueue({
    required int startIndex,
    required int startAtMs,
  }) async {
    final List<MediaItem> queue = _handler.queue.value;
    if (queue.isEmpty) {
      _castedSignature = '';
      _castedSongId = null;
      return;
    }
    final String token = await _api.castToken();
    final List<CastTrack> tracks = <CastTrack>[];
    for (final MediaItem item in queue) {
      final String? songId = item.extras?['songId'] as String?;
      if (songId == null) continue;
      final String? artworkId = item.extras?['artworkId'] as String?;
      tracks.add(
        CastTrack(
          songId: songId,
          url: _api.castStreamUrl(songId, token),
          title: item.title,
          artist: item.artist ?? '',
          album: item.album ?? '',
          imageUrl: artworkId == null
              ? ''
              : _api.castCoverArtUrl(artworkId, token),
        ),
      );
    }
    if (tracks.isEmpty) return;
    final int idx = startIndex.clamp(0, tracks.length - 1);
    await _service.loadQueue(
      tracks: tracks,
      startIndex: idx,
      startAtMs: startAtMs,
    );
    _castedSignature = _signatureOf(queue);
    _castedSongId = tracks[idx].songId;
  }

  String _signatureOf(List<MediaItem> queue) {
    return queue.map((MediaItem it) => it.extras?['songId'] ?? '').join(',');
  }

  int _asInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  // ------------------------------------------------------ commandes interface

  Future<void> startDiscovery() => _service.startDiscovery();
  Future<void> stopDiscovery() => _service.stopDiscovery();
  Future<void> selectDevice(String id) => _service.selectRoute(id);
  Future<void> disconnect() => _service.endSession();

  Future<void> toggleRemotePlayPause() =>
      state.remotePlaying ? _service.pause() : _service.play();
  @override
  Future<void> remoteSetVolume(double volume) => _service.setVolume(volume);

  // ------------------------------------- commandes relayees par le handler
  // (interface, notification systeme, boutons de casque)

  @override
  Future<void> remotePlay() => _service.play();

  @override
  Future<void> remotePause() => _service.pause();

  @override
  Future<void> remoteNext() => _service.next();

  @override
  Future<void> remotePrevious() => _service.previous();

  @override
  Future<void> remoteSeek(Duration position) =>
      _service.seek(position.inMilliseconds);

  @override
  Future<void> remoteStop() => _service.stop();

  /// Le recepteur par defaut ne sait pas viser un element de file par index :
  /// on lui renvoie la file en repartant du titre demande.
  @override
  Future<void> remoteSkipToIndex(int index) =>
      _tryCast(startIndex: index, startAtMs: 0);

  /// Recopie l'etat du recepteur dans la notification systeme et l'ecran
  /// verrouille, que le handler ne peut plus alimenter depuis le lecteur local.
  void _publishRemoteState({String? songId}) {
    _handler.publishRemoteState(
      playing: state.remotePlaying,
      position: state.remotePosition,
      songId: songId,
    );
  }

  @override
  Future<void> close() async {
    await _eventsSub?.cancel();
    await _queueSub?.cancel();
    return super.close();
  }
}
