import 'package:audio_service/audio_service.dart';
import 'package:get_it/get_it.dart';

import '../../shared/api/api_client.dart';
import '../../shared/api/auth_store.dart';
import '../../shared/audio/playback_service.dart';
import '../../shared/audio/queue_sync_service.dart';
import '../../shared/audio/scrobble_tracker.dart';
import '../../shared/audio/youggy_audio_handler.dart';
import '../../shared/cast/cast_service.dart';
import '../../shared/data/library_scope.dart';
import '../theme/accent_controller.dart';
import '../theme/app_colors.dart';

final GetIt sl = GetIt.instance;

/// Enregistre les dépendances et démarre le service audio en arrière-plan.
Future<void> configureDependencies() async {
  final AuthStore authStore = AuthStore();
  final ApiClient api = ApiClient(authStore: authStore);
  api.useBaseUrl(await authStore.readBaseUrl());

  final YouggyAudioHandler handler = await AudioService.init<YouggyAudioHandler>(
    builder: YouggyAudioHandler.new,
    config: AudioServiceConfig(
      androidNotificationChannelId: 'ovh.huguesdehen.youggydrome.audio',
      androidNotificationChannelName: 'Lecture YouggyDrome',
      androidNotificationOngoing: true,
      androidStopForegroundOnPause: true,
      notificationColor: AppColors.primary,
    ),
  );

  final PlaybackService playback = PlaybackService(handler: handler, api: api);
  final ScrobbleTracker scrobble = ScrobbleTracker(
    api: api,
    trackChanges: handler.trackChanges,
    positions: handler.player.positionStream,
  )..start();
  final QueueSyncService queueSync =
      QueueSyncService(api: api, handler: handler, playback: playback)..start();

  sl
    ..registerSingleton<AuthStore>(authStore)
    ..registerSingleton<ApiClient>(api)
    ..registerSingleton<AccentController>(AccentController(store: authStore, api: api))
    ..registerSingleton<LibraryScope>(LibraryScope(api))
    ..registerSingleton<YouggyAudioHandler>(handler)
    ..registerSingleton<PlaybackService>(playback)
    ..registerSingleton<ScrobbleTracker>(scrobble)
    ..registerSingleton<QueueSyncService>(queueSync)
    ..registerSingleton<CastService>(CastService());
}
