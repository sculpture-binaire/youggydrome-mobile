import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../shared/api/api_client.dart';
import '../../../../shared/audio/queue_sync_service.dart';
import '../../../../shared/audio/youggy_audio_handler.dart';
import '../../../../shared/data/library_scope.dart';

part 'auth_event.dart';
part 'auth_state.dart';

/// Pilote la session : restauration au démarrage, connexion, perte de session.
class AuthBloc extends Bloc<AuthEvent, AuthState> {
  AuthBloc({
    required ApiClient api,
    required LibraryScope scope,
    required QueueSyncService queueSync,
    required YouggyAudioHandler handler,
  })  : _api = api,
        _scope = scope,
        _queueSync = queueSync,
        _handler = handler,
        super(const AuthState()) {
    on<AuthStarted>(_onStarted);
    on<AuthLoginSubmitted>(_onLogin);
    on<AuthLogoutRequested>(_onLogout);
    on<AuthSessionLost>(_onSessionLost);
    _sessionSub = _api.onSessionLost.listen((_) => add(const AuthSessionLost()));
  }

  final ApiClient _api;
  final LibraryScope _scope;
  final QueueSyncService _queueSync;
  final YouggyAudioHandler _handler;
  late final StreamSubscription<void> _sessionSub;

  Future<void> _onStarted(AuthStarted event, Emitter<AuthState> emit) async {
    emit(state.copyWith(status: AuthStatus.checking));
    final bool restored = await _api.restore();
    if (!restored) {
      emit(const AuthState(status: AuthStatus.unauthenticated));
      return;
    }
    emit(AuthState(status: AuthStatus.authenticated, username: _api.username));
    unawaited(_queueSync.restore());
  }

  Future<void> _onLogin(AuthLoginSubmitted event, Emitter<AuthState> emit) async {
    emit(const AuthState(status: AuthStatus.unauthenticated, submitting: true));
    try {
      final String username = await _api.login(
        username: event.username.trim(),
        password: event.password,
        baseUrl: event.baseUrl.trim(),
      );
      _scope.reset();
      emit(AuthState(status: AuthStatus.authenticated, username: username));
      unawaited(_queueSync.restore());
    } on ApiException catch (error) {
      emit(AuthState(status: AuthStatus.unauthenticated, errorMessage: error.message));
    }
  }

  Future<void> _onLogout(AuthLogoutRequested event, Emitter<AuthState> emit) async {
    await _handler.clearQueue();
    await _api.logout();
    _scope.reset();
    emit(const AuthState(status: AuthStatus.unauthenticated));
  }

  Future<void> _onSessionLost(AuthSessionLost event, Emitter<AuthState> emit) async {
    if (state.status != AuthStatus.authenticated) return;
    await _handler.clearQueue();
    emit(const AuthState(
      status: AuthStatus.unauthenticated,
      errorMessage: 'Session expirée, reconnecte-toi.',
    ));
  }

  @override
  Future<void> close() async {
    await _sessionSub.cancel();
    return super.close();
  }
}
