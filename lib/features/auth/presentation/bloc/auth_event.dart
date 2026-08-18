part of 'auth_bloc.dart';

sealed class AuthEvent extends Equatable {
  const AuthEvent();

  @override
  List<Object?> get props => const <Object?>[];
}

/// Démarrage de l'application : tente de restaurer la session persistée.
class AuthStarted extends AuthEvent {
  const AuthStarted();
}

class AuthLoginSubmitted extends AuthEvent {
  const AuthLoginSubmitted({
    required this.username,
    required this.password,
    required this.baseUrl,
  });

  final String username;
  final String password;
  final String baseUrl;

  @override
  List<Object?> get props => <Object?>[username, password, baseUrl];
}

class AuthLogoutRequested extends AuthEvent {
  const AuthLogoutRequested();
}

/// Le renouvellement silencieux a échoué : retour à l'écran de connexion.
class AuthSessionLost extends AuthEvent {
  const AuthSessionLost();
}
