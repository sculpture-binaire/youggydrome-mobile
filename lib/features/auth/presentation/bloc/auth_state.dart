part of 'auth_bloc.dart';

/// `checking` ne couvre que la vérification de session au démarrage : c'est le
/// seul cas où l'application doit rester sur le splash. Une connexion manuelle
/// garde le statut `unauthenticated` et signale son avancement par [submitting],
/// sinon le routeur remplacerait l'écran de connexion et effacerait le formulaire.
enum AuthStatus { unknown, checking, authenticated, unauthenticated }

class AuthState extends Equatable {
  const AuthState({
    this.status = AuthStatus.unknown,
    this.username,
    this.errorMessage,
    this.submitting = false,
  });

  final AuthStatus status;
  final String? username;
  final String? errorMessage;
  final bool submitting;

  AuthState copyWith({
    AuthStatus? status,
    String? username,
    String? errorMessage,
    bool? submitting,
  }) {
    return AuthState(
      status: status ?? this.status,
      username: username ?? this.username,
      errorMessage: errorMessage,
      submitting: submitting ?? this.submitting,
    );
  }

  @override
  List<Object?> get props => <Object?>[status, username, errorMessage, submitting];
}
