import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';

/// Sortie de lecture déportée (récepteur Google Cast).
///
/// Tant qu'une cible est branchée sur le handler, **le lecteur local ne produit
/// aucun son** et toutes les commandes de transport lui sont relayées — y
/// compris celles de la notification système et des boutons de casque.
abstract class RemotePlaybackTarget {
  Future<void> remotePlay();
  Future<void> remotePause();
  Future<void> remoteNext();
  Future<void> remotePrevious();
  Future<void> remoteSeek(Duration position);

  /// Saute au titre [index] de la file (le récepteur par défaut ne sait pas
  /// viser un élément de file : la cible recharge la file à cet index).
  Future<void> remoteSkipToIndex(int index);

  Future<void> remoteStop();
  Future<void> remoteSetVolume(double volume);
}

/// Handler audio_service : seul propriétaire du lecteur just_audio.
///
/// Il expose l'état de lecture (`playbackState`, `mediaItem`, `queue`) que
/// consomment la notification système, l'écran verrouillé et l'interface.
class YouggyAudioHandler extends BaseAudioHandler
    with QueueHandler, SeekHandler {
  YouggyAudioHandler({AudioPlayer? player})
    : _player = player ?? AudioPlayer() {
    _player.playbackEventStream.listen(
      _broadcastState,
      onError: _onPlayerError,
    );
    _player.currentIndexStream.listen(_onIndexChanged);
    _player.playerStateStream.listen(_onPlayerStateChanged);
  }

  final AudioPlayer _player;

  /// Récepteur Cast actif, `null` quand la lecture est locale.
  RemotePlaybackTarget? _remote;
  double _remoteVolume = 1;

  /// Émis à chaque changement de piste : alimente le scrobble et la sauvegarde de file.
  final StreamController<MediaItem?> _trackChanges =
      StreamController<MediaItem?>.broadcast();
  Stream<MediaItem?> get trackChanges => _trackChanges.stream;

  AudioPlayer get player => _player;
  Duration get position => _player.position;
  bool get isPlaying => _player.playing;

  /// Vrai quand la lecture est déportée sur un récepteur.
  bool get isRemote => _remote != null;

  /// Bascule la sortie audio. Passer une cible coupe immédiatement le son local ;
  /// passer `null` rend la main au lecteur du téléphone.
  ///
  /// C'est le point unique qui empêche le lecteur local de démarrer pendant une
  /// diffusion : le faire depuis le `CastCubit`, en réaction au changement de
  /// file, arrivait toujours trop tard (`pause()` est sans effet tant que rien
  /// ne joue, et `loadQueue` appelait `play()` juste après).
  Future<void> setRemoteTarget(RemotePlaybackTarget? target) async {
    _remote = target;
    if (target != null) {
      publishRemoteVolume(_remoteVolume);
      await _player.pause();
    } else {
      androidPlaybackInfo.add(LocalAndroidPlaybackInfo());
    }
  }

  /// Remplace la file par [items] et démarre à [startIndex].
  ///
  /// La file est toujours préparée dans le lecteur local, même en diffusion :
  /// c'est ce qui permet de reprendre au bon endroit à la déconnexion.
  Future<void> loadQueue(
    List<MediaItem> items, {
    int startIndex = 0,
    Duration position = Duration.zero,
    bool autoPlay = true,
  }) async {
    if (items.isEmpty) return;
    final int index = startIndex.clamp(0, items.length - 1);
    queue.add(items);
    mediaItem.add(items[index]);
    await _player.setAudioSources(
      items.map(_toSource).toList(growable: false),
      initialIndex: index,
      initialPosition: position,
    );
    _trackChanges.add(items[index]);
    if (autoPlay && _remote == null) await _player.play();
  }

  AudioSource _toSource(MediaItem item) =>
      AudioSource.uri(Uri.parse(item.id), tag: item);

  @override
  Future<void> addQueueItems(List<MediaItem> mediaItems) async {
    if (mediaItems.isEmpty) return;
    queue.add(<MediaItem>[...queue.value, ...mediaItems]);
    await _player.addAudioSources(
      mediaItems.map(_toSource).toList(growable: false),
    );
  }

  @override
  Future<void> addQueueItem(MediaItem mediaItem) =>
      addQueueItems(<MediaItem>[mediaItem]);

  /// Insère juste après la piste courante (« Lire ensuite »).
  Future<void> playNext(MediaItem item) async {
    final int at = (_player.currentIndex ?? -1) + 1;
    final List<MediaItem> items = <MediaItem>[...queue.value]..insert(at, item);
    queue.add(items);
    await _player.insertAudioSource(at, _toSource(item));
  }

  @override
  Future<void> removeQueueItemAt(int index) async {
    final List<MediaItem> items = <MediaItem>[...queue.value];
    if (index < 0 || index >= items.length) return;
    items.removeAt(index);
    queue.add(items);
    await _player.removeAudioSourceAt(index);
  }

  Future<void> moveQueueItem(int from, int to) async {
    final List<MediaItem> items = <MediaItem>[...queue.value];
    if (from < 0 || from >= items.length || to < 0 || to >= items.length) {
      return;
    }
    items.insert(to, items.removeAt(from));
    queue.add(items);
    await _player.moveAudioSource(from, to);
  }

  Future<void> clearQueue() async {
    await _remote?.remoteStop();
    await _player.stop();
    await _player.setAudioSources(const <AudioSource>[]);
    queue.add(const <MediaItem>[]);
    mediaItem.add(null);
    _trackChanges.add(null);
    playbackState.add(
      playbackState.value.copyWith(
        processingState: AudioProcessingState.idle,
        playing: false,
        queueIndex: null,
      ),
    );
  }

  @override
  Future<void> play() async {
    final RemotePlaybackTarget? remote = _remote;
    if (remote != null) return remote.remotePlay();
    return _player.play();
  }

  @override
  Future<void> pause() async {
    final RemotePlaybackTarget? remote = _remote;
    if (remote != null) return remote.remotePause();
    return _player.pause();
  }

  @override
  Future<void> seek(Duration position) async {
    final RemotePlaybackTarget? remote = _remote;
    if (remote != null) return remote.remoteSeek(position);
    return _player.seek(position);
  }

  @override
  Future<void> skipToQueueItem(int index) async {
    if (index < 0 || index >= queue.value.length) return;
    final RemotePlaybackTarget? remote = _remote;
    if (remote != null) {
      mediaItem.add(queue.value[index]);
      return remote.remoteSkipToIndex(index);
    }
    await _player.seek(Duration.zero, index: index);
    if (!_player.playing) await _player.play();
  }

  @override
  Future<void> skipToNext() async {
    final RemotePlaybackTarget? remote = _remote;
    if (remote != null) return remote.remoteNext();
    return _player.seekToNext();
  }

  @override
  Future<void> skipToPrevious() async {
    final RemotePlaybackTarget? remote = _remote;
    if (remote != null) return remote.remotePrevious();
    // Convention des lecteurs : revenir au début si la piste est déjà entamée.
    if (_player.position > const Duration(seconds: 3)) {
      await _player.seek(Duration.zero);
      return;
    }
    await _player.seekToPrevious();
  }

  @override
  Future<void> stop() async {
    await _remote?.remoteStop();
    await _player.stop();
    await super.stop();
  }

  @override
  Future<void> setShuffleMode(AudioServiceShuffleMode shuffleMode) async {
    final bool enabled = shuffleMode != AudioServiceShuffleMode.none;
    if (enabled) await _player.shuffle();
    await _player.setShuffleModeEnabled(enabled);
    playbackState.add(playbackState.value.copyWith(shuffleMode: shuffleMode));
  }

  @override
  Future<void> setRepeatMode(AudioServiceRepeatMode repeatMode) async {
    await _player.setLoopMode(switch (repeatMode) {
      AudioServiceRepeatMode.one => LoopMode.one,
      AudioServiceRepeatMode.none => LoopMode.off,
      _ => LoopMode.all,
    });
    playbackState.add(playbackState.value.copyWith(repeatMode: repeatMode));
  }

  Future<void> setVolume(double volume) async {
    final double value = volume.clamp(0.0, 1.0);
    final RemotePlaybackTarget? remote = _remote;
    if (remote != null) {
      // Update immediately so repeated hardware presses accumulate correctly.
      publishRemoteVolume(value);
      await remote.remoteSetVolume(value);
    } else {
      await _player.setVolume(value);
    }
  }

  double get volume => isRemote ? _remoteVolume : _player.volume;

  /// Declare the Cast receiver as Android's volume target (also on lock screen).
  void publishRemoteVolume(double volume) {
    if (!isRemote || !volume.isFinite) return;
    _remoteVolume = volume.clamp(0.0, 1.0);
    androidPlaybackInfo.add(
      RemoteAndroidPlaybackInfo(
        volumeControlType: AndroidVolumeControlType.absolute,
        maxVolume: 100,
        volume: (_remoteVolume * 100).round(),
      ),
    );
  }

  @override
  Future<void> androidSetRemoteVolume(int volumeIndex) async {
    if (isRemote) await setVolume(volumeIndex / 100);
  }

  @override
  Future<void> androidAdjustRemoteVolume(
    AndroidVolumeDirection direction,
  ) async {
    if (isRemote && direction != AndroidVolumeDirection.same) {
      await setVolume(_remoteVolume + direction.index * 0.05);
    }
  }

  /// Reflète l'état du récepteur dans la notification système et l'interface
  /// pendant une diffusion : sans cela, la notification afficherait l'état du
  /// lecteur local, resté en pause.
  void publishRemoteState({
    required bool playing,
    required Duration position,
    String? songId,
  }) {
    if (_remote == null) return;
    final List<MediaItem> items = queue.value;
    final int index = items.indexWhere(
      (MediaItem item) =>
          item.extras?['songId'] ==
          (songId ?? mediaItem.value?.extras?['songId']),
    );
    if (index >= 0 && mediaItem.value != items[index]) {
      mediaItem.add(items[index]);
      _trackChanges.add(items[index]);
    }
    playbackState.add(
      playbackState.value.copyWith(
        controls: _controlsFor(playing: playing),
        systemActions: const <MediaAction>{MediaAction.seek},
        androidCompactActionIndices: const <int>[0, 1, 2],
        processingState: AudioProcessingState.ready,
        playing: playing,
        updatePosition: position,
        bufferedPosition: position,
        speed: 1,
        queueIndex: index >= 0 ? index : playbackState.value.queueIndex,
      ),
    );
  }

  void _onIndexChanged(int? index) {
    if (_remote != null) return;
    final List<MediaItem> items = queue.value;
    if (index == null || index < 0 || index >= items.length) return;
    mediaItem.add(items[index]);
    _trackChanges.add(items[index]);
  }

  void _onPlayerStateChanged(PlayerState state) {
    if (state.processingState == ProcessingState.completed &&
        !_player.playing) {
      _trackChanges.add(null);
    }
  }

  void _onPlayerError(Object error, StackTrace stackTrace) {
    playbackState.add(
      playbackState.value.copyWith(
        processingState: AudioProcessingState.error,
        errorMessage: 'Lecture impossible.',
      ),
    );
  }

  void _broadcastState(PlaybackEvent event) {
    // En diffusion, l'état affiché est celui du récepteur (`publishRemoteState`) :
    // le lecteur local est en pause et écraserait la notification.
    if (_remote != null) return;
    final bool playing = _player.playing;
    playbackState.add(
      playbackState.value.copyWith(
        controls: _controlsFor(playing: playing),
        systemActions: const <MediaAction>{MediaAction.seek},
        androidCompactActionIndices: const <int>[0, 1, 2],
        processingState: _mapProcessingState(_player.processingState),
        playing: playing,
        updatePosition: _player.position,
        bufferedPosition: _player.bufferedPosition,
        speed: _player.speed,
        queueIndex: event.currentIndex,
      ),
    );
  }

  List<MediaControl> _controlsFor({required bool playing}) {
    return <MediaControl>[
      MediaControl.skipToPrevious,
      if (playing) MediaControl.pause else MediaControl.play,
      MediaControl.skipToNext,
      MediaControl.stop,
    ];
  }

  AudioProcessingState _mapProcessingState(ProcessingState state) {
    return switch (state) {
      ProcessingState.idle => AudioProcessingState.idle,
      ProcessingState.loading => AudioProcessingState.loading,
      ProcessingState.buffering => AudioProcessingState.buffering,
      ProcessingState.ready => AudioProcessingState.ready,
      ProcessingState.completed => AudioProcessingState.completed,
    };
  }

  Future<void> shutdown() async {
    await _trackChanges.close();
    await _player.dispose();
  }
}
