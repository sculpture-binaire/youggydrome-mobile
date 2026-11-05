import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:rxdart/rxdart.dart';

import '../../../../shared/audio/playback_service.dart';
import '../../../../shared/audio/queue_sync_service.dart';
import '../../../../shared/audio/youggy_audio_handler.dart';

/// Position de lecture, diffusée séparément de l'état structurel pour éviter de
/// reconstruire tout l'écran plusieurs fois par seconde.
class PlaybackProgress extends Equatable {
  const PlaybackProgress({
    this.position = Duration.zero,
    this.buffered = Duration.zero,
    this.total = Duration.zero,
  });

  final Duration position;
  final Duration buffered;
  final Duration total;

  /// Avancement borné à [0, 1] ; 0 quand la durée est encore inconnue.
  double get fraction {
    if (total.inMilliseconds <= 0) return 0;
    return (position.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0);
  }

  @override
  List<Object?> get props => <Object?>[position, buffered, total];
}

class PlayerState extends Equatable {
  const PlayerState({
    this.current,
    this.queue = const <MediaItem>[],
    this.queueIndex,
    this.playing = false,
    this.processingState = AudioProcessingState.idle,
    this.shuffleEnabled = false,
    this.repeatMode = AudioServiceRepeatMode.none,
    this.volume = 1,
  });

  final MediaItem? current;
  final List<MediaItem> queue;
  final int? queueIndex;
  final bool playing;
  final AudioProcessingState processingState;
  final bool shuffleEnabled;
  final AudioServiceRepeatMode repeatMode;
  final double volume;

  bool get hasTrack => current != null;
  bool get isBuffering =>
      processingState == AudioProcessingState.loading ||
      processingState == AudioProcessingState.buffering;

  String? get currentSongId => current?.extras?['songId'] as String?;
  String? get artworkId => current?.extras?['artworkId'] as String?;

  PlayerState copyWith({
    MediaItem? current,
    bool clearCurrent = false,
    List<MediaItem>? queue,
    int? queueIndex,
    bool? playing,
    AudioProcessingState? processingState,
    bool? shuffleEnabled,
    AudioServiceRepeatMode? repeatMode,
    double? volume,
  }) {
    return PlayerState(
      current: clearCurrent ? null : (current ?? this.current),
      queue: queue ?? this.queue,
      queueIndex: queueIndex ?? this.queueIndex,
      playing: playing ?? this.playing,
      processingState: processingState ?? this.processingState,
      shuffleEnabled: shuffleEnabled ?? this.shuffleEnabled,
      repeatMode: repeatMode ?? this.repeatMode,
      volume: volume ?? this.volume,
    );
  }

  @override
  List<Object?> get props => <Object?>[
    current,
    queue,
    queueIndex,
    playing,
    processingState,
    shuffleEnabled,
    repeatMode,
    volume,
  ];
}

/// Projette l'état du service audio vers l'interface et relaie les commandes.
class PlayerCubit extends Cubit<PlayerState> {
  PlayerCubit({
    required YouggyAudioHandler handler,
    required PlaybackService playback,
    required QueueSyncService queueSync,
  }) : _handler = handler,
       _playback = playback,
       _queueSync = queueSync,
       super(const PlayerState()) {
    _stateSub = _handler.playbackState.listen(_onPlaybackState);
    _itemSub = _handler.mediaItem.listen(_onMediaItem);
    _queueSub = _handler.queue.listen(_onQueue);
    _volumeSub = _handler.androidPlaybackInfo.listen((
      AndroidPlaybackInfo info,
    ) {
      emit(state.copyWith(volume: _handler.volume));
    });
  }

  final YouggyAudioHandler _handler;
  final PlaybackService _playback;
  final QueueSyncService _queueSync;

  late final StreamSubscription<PlaybackState> _stateSub;
  late final StreamSubscription<MediaItem?> _itemSub;
  late final StreamSubscription<List<MediaItem>> _queueSub;
  late final StreamSubscription<AndroidPlaybackInfo> _volumeSub;

  PlaybackService get playback => _playback;

  /// Flux d'avancement combinant position, tampon et durée.
  Stream<PlaybackProgress> get progressStream {
    return Rx.combineLatest3<Duration, Duration, Duration?, PlaybackProgress>(
      _handler.player.positionStream,
      _handler.player.bufferedPositionStream,
      _handler.player.durationStream,
      (Duration position, Duration buffered, Duration? total) =>
          PlaybackProgress(
            position: position,
            buffered: buffered,
            total: total ?? state.current?.duration ?? Duration.zero,
          ),
    );
  }

  void _onPlaybackState(PlaybackState playbackState) {
    emit(
      state.copyWith(
        playing: playbackState.playing,
        processingState: playbackState.processingState,
        queueIndex: playbackState.queueIndex,
        shuffleEnabled:
            playbackState.shuffleMode != AudioServiceShuffleMode.none,
        repeatMode: playbackState.repeatMode,
      ),
    );
  }

  void _onMediaItem(MediaItem? item) {
    emit(
      item == null
          ? state.copyWith(clearCurrent: true)
          : state.copyWith(current: item),
    );
  }

  void _onQueue(List<MediaItem> queue) {
    emit(state.copyWith(queue: queue));
    if (queue.isEmpty) emit(state.copyWith(clearCurrent: true));
  }

  Future<void> togglePlayPause() {
    return state.playing ? _handler.pause() : _handler.play();
  }

  Future<void> next() => _handler.skipToNext();

  Future<void> previous() => _handler.skipToPrevious();

  Future<void> seek(Duration position) => _handler.seek(position);

  Future<void> skipTo(int index) => _handler.skipToQueueItem(index);

  Future<void> toggleShuffle() {
    return _handler.setShuffleMode(
      state.shuffleEnabled
          ? AudioServiceShuffleMode.none
          : AudioServiceShuffleMode.all,
    );
  }

  /// Cycle aucun → tout → un seul titre, comme les lecteurs usuels.
  Future<void> cycleRepeat() {
    final AudioServiceRepeatMode next = switch (state.repeatMode) {
      AudioServiceRepeatMode.none => AudioServiceRepeatMode.all,
      AudioServiceRepeatMode.all => AudioServiceRepeatMode.one,
      _ => AudioServiceRepeatMode.none,
    };
    return _handler.setRepeatMode(next);
  }

  Future<void> setVolume(double volume) async {
    await _handler.setVolume(volume);
    emit(state.copyWith(volume: _handler.volume));
  }

  Future<void> removeFromQueue(int index) async {
    await _handler.removeQueueItemAt(index);
    _queueSync.schedulePush();
  }

  Future<void> moveInQueue(int from, int to) async {
    await _handler.moveQueueItem(from, to);
    _queueSync.schedulePush();
  }

  Future<void> clearQueue() async {
    await _handler.clearQueue();
    _queueSync.schedulePush();
  }

  @override
  Future<void> close() async {
    await _stateSub.cancel();
    await _itemSub.cancel();
    await _queueSub.cancel();
    await _volumeSub.cancel();
    return super.close();
  }
}
