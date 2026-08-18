import 'package:audio_session/audio_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'core/di/injection.dart';
import 'core/routing/app_router.dart';
import 'core/theme/accent_controller.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/presentation/bloc/auth_bloc.dart';
import 'features/player/presentation/bloc/player_cubit.dart';
import 'shared/api/api_client.dart';
import 'shared/audio/playback_service.dart';
import 'shared/audio/queue_sync_service.dart';
import 'shared/audio/youggy_audio_handler.dart';
import 'shared/cast/cast_cubit.dart';
import 'shared/cast/cast_service.dart';
import 'shared/data/library_scope.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
  ));
  await configureDependencies();
  await sl<AccentController>().loadLocal(); // couleur d'accent mémorisée (avant premier rendu)
  await _configureAudioSession();
  runApp(const YouggyDromeApp());
}

/// Profil « musique » : pause sur écouteurs débranchés, respect des interruptions.
Future<void> _configureAudioSession() async {
  final AudioSession session = await AudioSession.instance;
  await session.configure(const AudioSessionConfiguration.music());
}

class YouggyDromeApp extends StatefulWidget {
  const YouggyDromeApp({super.key});

  @override
  State<YouggyDromeApp> createState() => _YouggyDromeAppState();
}

class _YouggyDromeAppState extends State<YouggyDromeApp> with WidgetsBindingObserver {
  late final AuthBloc _authBloc = AuthBloc(
    api: sl<ApiClient>(),
    scope: sl<LibraryScope>(),
    queueSync: sl<QueueSyncService>(),
    handler: sl<YouggyAudioHandler>(),
  )..add(const AuthStarted());

  late final PlayerCubit _playerCubit = PlayerCubit(
    handler: sl<YouggyAudioHandler>(),
    playback: sl<PlaybackService>(),
    queueSync: sl<QueueSyncService>(),
  );
  late final CastCubit _castCubit = CastCubit(
    service: sl<CastService>(),
    handler: sl<YouggyAudioHandler>(),
    api: sl<ApiClient>(),
  );

  late final GoRouter _router = createRouter(_authBloc);

  final AccentController _accent = sl<AccentController>();

  /// Permet de signaler un échec de diffusion depuis n'importe quel écran :
  /// pendant une diffusion, le lecteur local est volontairement coupé, une
  /// erreur silencieuse laisserait donc l'application muette sans explication.
  final GlobalKey<ScaffoldMessengerState> _messengerKey =
      GlobalKey<ScaffoldMessengerState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  /// Le passage en arrière-plan est le meilleur moment pour figer la file côté serveur.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) sl<QueueSyncService>().pushNow();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _playerCubit.close();
    _castCubit.close();
    _authBloc.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: <BlocProvider<dynamic>>[
        BlocProvider<AuthBloc>.value(value: _authBloc),
        BlocProvider<PlayerCubit>.value(value: _playerCubit),
        BlocProvider<CastCubit>.value(value: _castCubit),
      ],
      child: BlocListener<CastCubit, CastState>(
        listenWhen: (CastState a, CastState b) =>
            b.errorMessage != null && a.errorMessage != b.errorMessage,
        listener: (BuildContext context, CastState state) {
          _messengerKey.currentState
            ?..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text(state.errorMessage!)));
        },
        child: BlocListener<AuthBloc, AuthState>(
          listenWhen: (AuthState a, AuthState b) =>
              a.status != b.status && b.status == AuthStatus.authenticated,
          listener: (BuildContext context, AuthState state) => _accent.syncFromServer(),
          child: ValueListenableBuilder<Color>(
            valueListenable: _accent,
            builder: (BuildContext context, Color _, Widget? __) => MaterialApp.router(
              title: 'YouggyDrome',
              debugShowCheckedModeBanner: false,
              theme: AppTheme.build(),
              scaffoldMessengerKey: _messengerKey,
              routerConfig: _router,
            ),
          ),
        ),
      ),
    );
  }
}
