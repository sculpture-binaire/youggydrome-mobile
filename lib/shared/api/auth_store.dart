import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Session persistée : jeton, échéance, identifiants Navidrome et URL du serveur.
///
/// Le JWT du BFF embarque le token Subsonic MD5 de l'utilisateur : il est traité
/// comme un secret et ne quitte jamais le stockage chiffré. Les identifiants sont
/// conservés parce que l'API n'offre aucun refresh token — c'est le seul moyen de
/// renouveler une session expirée sans réafficher l'écran de connexion.
class AuthStore {
  AuthStore({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  static const String defaultBaseUrl = 'https://youggydrome.example.com';

  static const String _kToken = 'yd_token';
  static const String _kExpiresAt = 'yd_expires_at';
  static const String _kUsername = 'yd_username';
  static const String _kPassword = 'yd_password';
  static const String _kBaseUrl = 'yd_base_url';
  static const String _kAccent = 'yd_accent';

  final FlutterSecureStorage _storage;

  Future<StoredSession?> read() async {
    final Map<String, String> all = await _storage.readAll();
    final String? token = all[_kToken];
    final String? username = all[_kUsername];
    if (token == null || username == null) return null;
    return StoredSession(
      token: token,
      username: username,
      password: all[_kPassword],
      baseUrl: all[_kBaseUrl] ?? defaultBaseUrl,
      expiresAt: DateTime.tryParse(all[_kExpiresAt] ?? ''),
    );
  }

  Future<String> readBaseUrl() async {
    return await _storage.read(key: _kBaseUrl) ?? defaultBaseUrl;
  }

  /// Couleur d'accent mémorisée localement (repli par appareil, format `#RRGGBB`).
  Future<String?> readAccent() async {
    return _storage.read(key: _kAccent);
  }

  /// Mémorise la couleur d'accent choisie (conservée même après déconnexion).
  Future<void> saveAccent(String accentColor) async {
    await _storage.write(key: _kAccent, value: accentColor);
  }

  Future<void> save({
    required String token,
    required String username,
    required String password,
    required String baseUrl,
    required Duration validity,
  }) async {
    final DateTime expiresAt = DateTime.now().add(validity);
    await _storage.write(key: _kToken, value: token);
    await _storage.write(key: _kExpiresAt, value: expiresAt.toIso8601String());
    await _storage.write(key: _kUsername, value: username);
    await _storage.write(key: _kPassword, value: password);
    await _storage.write(key: _kBaseUrl, value: baseUrl);
  }

  Future<void> clear() async {
    for (final String key in <String>[_kToken, _kExpiresAt, _kUsername, _kPassword]) {
      await _storage.delete(key: key);
    }
  }
}

/// Session lue depuis le stockage chiffré.
class StoredSession {
  const StoredSession({
    required this.token,
    required this.username,
    required this.baseUrl,
    this.password,
    this.expiresAt,
  });

  final String token;
  final String username;
  final String baseUrl;
  final String? password;
  final DateTime? expiresAt;

  bool get isExpired {
    final DateTime? at = expiresAt;
    return at != null && DateTime.now().isAfter(at);
  }

  /// Vrai quand la session vivra moins de 24 h : on la renouvelle par anticipation.
  bool get needsRenewal {
    final DateTime? at = expiresAt;
    if (at == null) return false;
    return at.difference(DateTime.now()) < const Duration(hours: 24);
  }

  bool get canRelogin => (password ?? '').isNotEmpty;
}
