import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../models/json_utils.dart';
import '../models/search_result.dart';
import '../models/subsonic_album.dart';
import '../models/subsonic_artist.dart';
import '../models/subsonic_playlist.dart';
import '../models/subsonic_song.dart';
import 'auth_store.dart';

/// Erreur applicative portant le message français renvoyé par le BFF.
class ApiException implements Exception {
  ApiException(this.message, [this.statusCode]);

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

/// Session invalide et non renouvelable : l'écran de connexion doit reprendre la main.
class UnauthorizedException extends ApiException {
  UnauthorizedException() : super('Session expirée, reconnecte-toi.', 401);
}

/// Client de l'API YouggyDrome (`/api/v1`).
///
/// Le jeton est envoyé en en-tête `Authorization`, sauf pour les URL de média
/// (flux audio, pochettes) qui le portent en query `?auth=` : ExoPlayer et la
/// notification média système ne transmettent pas d'en-tête personnalisé.
class ApiClient {
  ApiClient({required AuthStore authStore, http.Client? httpClient})
      : _authStore = authStore,
        _http = httpClient ?? http.Client();

  static const String apiPrefix = '/api/v1';
  static const Duration sessionValidity = Duration(days: 7);

  /// Sans borne, `http.Client` attend indéfiniment : un réseau qui avale les
  /// paquets laisserait l'interface tourner sans fin ni message.
  static const Duration requestTimeout = Duration(seconds: 20);

  final AuthStore _authStore;
  final http.Client _http;

  String _baseUrl = AuthStore.defaultBaseUrl;
  String? _token;
  String? _username;
  String? _password;

  /// Émet un événement quand la session est définitivement perdue.
  final StreamController<void> _sessionLost = StreamController<void>.broadcast();
  Stream<void> get onSessionLost => _sessionLost.stream;

  Future<void>? _reloginInFlight;

  String get baseUrl => _baseUrl;
  String? get token => _token;
  String? get username => _username;
  bool get hasSession => _token != null;

  /// Restaure la session persistée. Renvoie `true` si un jeton exploitable existe.
  Future<bool> restore() async {
    final StoredSession? session = await _authStore.read();
    if (session == null) return false;
    _baseUrl = session.baseUrl;
    _token = session.token;
    _username = session.username;
    _password = session.password;
    if (session.isExpired || session.needsRenewal) {
      if (!session.canRelogin) return !session.isExpired;
      try {
        await _relogin();
      } on ApiException {
        return !session.isExpired;
      }
    }
    return true;
  }

  void useBaseUrl(String url) {
    _baseUrl = url.endsWith('/') ? url.substring(0, url.length - 1) : url;
  }

  // ---------------------------------------------------------------- transport

  Uri _uri(String path, [Map<String, dynamic>? query]) {
    final Map<String, String>? params = _cleanQuery(query);
    return Uri.parse('$_baseUrl$apiPrefix$path').replace(queryParameters: params);
  }

  Map<String, String>? _cleanQuery(Map<String, dynamic>? query) {
    if (query == null) return null;
    final Map<String, String> params = <String, String>{};
    query.forEach((String key, dynamic value) {
      if (value != null) params[key] = value.toString();
    });
    return params.isEmpty ? null : params;
  }

  Map<String, String> _headers({bool json = false}) {
    return <String, String>{
      if (json) 'Content-Type': 'application/json',
      if (_token != null) 'Authorization': 'Bearer $_token',
    };
  }

  /// Exécute la requête et rejoue une fois après re-connexion silencieuse sur 401.
  Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Map<String, dynamic>? query,
    Object? body,
    bool allowRetry = true,
  }) async {
    final http.Response response = await _perform(method, path, query, body);
    if (response.statusCode == 401 && allowRetry) {
      await _relogin();
      return _send(method, path, query: query, body: body, allowRetry: false);
    }
    return _decode(response);
  }

  Future<http.Response> _perform(
      String method, String path, Map<String, dynamic>? query, Object? body) {
    final Uri uri = _uri(path, query);
    final Map<String, String> headers = _headers(json: body != null);
    final String? payload = body == null ? null : jsonEncode(body);
    return _bounded(() => switch (method) {
          'GET' => _http.get(uri, headers: headers),
          'POST' => _http.post(uri, headers: headers, body: payload),
          'PUT' => _http.put(uri, headers: headers, body: payload),
          'PATCH' => _http.patch(uri, headers: headers, body: payload),
          'DELETE' => _http.delete(uri, headers: headers, body: payload),
          _ => throw ApiException('Méthode HTTP non gérée : $method'),
        });
  }

  /// Borne la requête et traduit les pannes réseau en message affichable. La
  /// requête est passée en fonction pour intercepter aussi les erreurs levées
  /// avant que le `Future` n'existe.
  Future<http.Response> _bounded(Future<http.Response> Function() request) async {
    try {
      return await request().timeout(requestTimeout);
    } on TimeoutException {
      throw ApiException('Le serveur ne répond pas.');
    } on SocketException catch (error) {
      throw ApiException('Serveur injoignable (${error.osError?.message ?? 'réseau'}).');
    } on HandshakeException {
      throw ApiException('Connexion sécurisée impossible avec le serveur.');
    } on http.ClientException catch (error) {
      throw ApiException('Échec de la requête : ${error.message}');
    }
  }

  Map<String, dynamic> _decode(http.Response response) {
    if (response.statusCode == 401) throw UnauthorizedException();
    final Map<String, dynamic> data = _parseBody(response);
    if (response.statusCode >= 200 && response.statusCode < 300) return data;
    throw ApiException(
      asString(data['error']) ?? 'Erreur ${response.statusCode}',
      response.statusCode,
    );
  }

  Map<String, dynamic> _parseBody(http.Response response) {
    if (response.bodyBytes.isEmpty) return const <String, dynamic>{};
    try {
      return asMap(jsonDecode(utf8.decode(response.bodyBytes)));
    } on FormatException {
      return const <String, dynamic>{};
    }
  }

  /// Renouvelle le jeton avec les identifiants stockés (une seule tentative
  /// partagée entre tous les appels concurrents).
  Future<void> _relogin() {
    return _reloginInFlight ??= _performRelogin().whenComplete(() {
      _reloginInFlight = null;
    });
  }

  Future<void> _performRelogin() async {
    final String? user = _username;
    final String? pass = _password;
    if (user == null || pass == null || pass.isEmpty) {
      _sessionLost.add(null);
      throw UnauthorizedException();
    }
    try {
      await login(username: user, password: pass);
    } on ApiException {
      _sessionLost.add(null);
      throw UnauthorizedException();
    }
  }

  // -------------------------------------------------------------------- auth

  Future<String> login({
    required String username,
    required String password,
    String? baseUrl,
  }) async {
    if (baseUrl != null) useBaseUrl(baseUrl);
    final http.Response response = await _bounded(() => _http.post(
          _uri('/auth/login'),
          headers: <String, String>{'Content-Type': 'application/json'},
          body: jsonEncode(<String, String>{'username': username, 'password': password}),
        ));
    final Map<String, dynamic> data = _decodeLogin(response);
    _token = asRequiredString(data['token']);
    _username = asString(data['username']) ?? username;
    _password = password;
    await _authStore.save(
      token: _token!,
      username: _username!,
      password: password,
      baseUrl: _baseUrl,
      validity: Duration(seconds: asInt(data['expiresInSeconds']) ?? sessionValidity.inSeconds),
    );
    return _username!;
  }

  /// Un 401 au login signifie « mauvais identifiants », pas « session expirée ».
  Map<String, dynamic> _decodeLogin(http.Response response) {
    final Map<String, dynamic> data = _parseBody(response);
    if (response.statusCode >= 200 && response.statusCode < 300) return data;
    throw ApiException(
      asString(data['error']) ?? 'Connexion impossible (${response.statusCode}).',
      response.statusCode,
    );
  }

  Future<void> logout() async {
    try {
      await _send('POST', '/auth/logout', allowRetry: false);
    } on ApiException {
      // La session locale doit être purgée même si le serveur est injoignable.
    }
    _token = null;
    _password = null;
    _username = null;
    await _authStore.clear();
  }

  // ----------------------------------------------------------------- médias

  /// URL de flux audio (jeton en query : requis par ExoPlayer).
  String streamUrl(String songId) {
    return _mediaUrl('/stream/${Uri.encodeComponent(songId)}');
  }

  /// URL de pochette. `size` cadre le redimensionnement fait par Navidrome.
  String coverArtUrl(String artworkId, {int size = 300}) {
    return _mediaUrl('/coverart/${Uri.encodeComponent(artworkId)}', <String, dynamic>{'size': size});
  }

  String _mediaUrl(String path, [Map<String, dynamic>? query]) {
    final Map<String, dynamic> params = <String, dynamic>{...?query};
    if (_token != null) params['auth'] = _token;
    return _uri(path, params).toString();
  }

  // ------------------------------------------------------------ bibliothèque

  Future<List<MusicFolder>> musicFolders() async {
    final Map<String, dynamic> data = await _send('GET', '/musicfolders');
    return MusicFolder.listFrom(data['musicFolder']);
  }

  Future<List<SubsonicAlbum>> albums({
    String type = 'alphabeticalByName',
    int size = 30,
    int offset = 0,
    String? genre,
    String? musicFolderId,
  }) async {
    final Map<String, dynamic> data = await _send('GET', '/albums', query: <String, dynamic>{
      'type': type,
      'size': size,
      'offset': offset,
      'genre': genre,
      'musicFolderId': musicFolderId,
    });
    return SubsonicAlbum.listFrom(data['album']);
  }

  Future<SubsonicAlbum> album(String id) async {
    final Map<String, dynamic> data = await _send('GET', '/albums/${Uri.encodeComponent(id)}');
    return SubsonicAlbum.fromJson(data);
  }

  Future<List<ArtistIndexEntry>> artistIndex({String? musicFolderId}) async {
    final Map<String, dynamic> data = await _send('GET', '/artists',
        query: <String, dynamic>{'musicFolderId': musicFolderId});
    return ArtistIndexEntry.listFrom(data['index']);
  }

  Future<SubsonicArtist> artist(String id) async {
    final Map<String, dynamic> data = await _send('GET', '/artists/${Uri.encodeComponent(id)}');
    return SubsonicArtist.fromJson(data);
  }

  Future<ArtistInfo> artistInfo(String id) async {
    final Map<String, dynamic> data =
        await _send('GET', '/artists/${Uri.encodeComponent(id)}/info');
    return ArtistInfo.fromJson(data);
  }

  Future<List<SubsonicGenre>> genres() async {
    final Map<String, dynamic> data = await _send('GET', '/genres');
    return SubsonicGenre.listFrom(data['genre']);
  }

  Future<List<SubsonicSong>> songsByGenre(String genre,
      {int count = 50, String? musicFolderId}) async {
    final Map<String, dynamic> data = await _send(
      'GET',
      '/genres/${Uri.encodeComponent(genre)}/songs',
      query: <String, dynamic>{'count': count, 'musicFolderId': musicFolderId},
    );
    return SubsonicSong.listFrom(data['song']);
  }

  Future<List<SubsonicSong>> randomSongs({int size = 50, String? musicFolderId}) async {
    final Map<String, dynamic> data = await _send('GET', '/songs/random',
        query: <String, dynamic>{'size': size, 'musicFolderId': musicFolderId});
    return SubsonicSong.listFrom(data['song']);
  }

  Future<MixedContent> search(String query, {int limit = 20, String? musicFolderId}) async {
    final Map<String, dynamic> data = await _send('GET', '/search', query: <String, dynamic>{
      'q': query,
      'artistCount': limit,
      'albumCount': limit,
      'songCount': limit,
      'musicFolderId': musicFolderId,
    });
    return MixedContent.fromJson(data);
  }

  Future<MixedContent> starred({String? musicFolderId}) async {
    final Map<String, dynamic> data = await _send('GET', '/starred',
        query: <String, dynamic>{'musicFolderId': musicFolderId});
    return MixedContent.fromJson(data);
  }

  /// Favori. Un seul des trois identifiants doit être fourni (contrainte Subsonic).
  Future<void> setStarred({
    required bool starred,
    String? songId,
    String? albumId,
    String? artistId,
  }) async {
    await _send('POST', starred ? '/star' : '/unstar', query: <String, dynamic>{
      'id': songId,
      'albumId': albumId,
      'artistId': artistId,
    });
  }

  /// Scrobble : `submission=false` annonce la lecture, `true` la comptabilise.
  Future<void> scrobble(String songId, {required bool submission}) async {
    await _send('POST', '/scrobble',
        query: <String, dynamic>{'id': songId, 'submission': submission});
  }

  // -------------------------------------------------------------- playlists

  Future<List<SubsonicPlaylist>> playlists() async {
    final Map<String, dynamic> data = await _send('GET', '/playlists');
    return SubsonicPlaylist.listFrom(data['playlist']);
  }

  Future<SubsonicPlaylist> playlist(String id) async {
    final Map<String, dynamic> data = await _send('GET', '/playlists/${Uri.encodeComponent(id)}');
    return SubsonicPlaylist.fromJson(data);
  }

  Future<SubsonicPlaylist> createPlaylist(String name, {List<String>? songIds}) async {
    final Map<String, dynamic> data = await _send('POST', '/playlists', body: <String, dynamic>{
      'name': name,
      if (songIds != null) 'songIds': songIds,
    });
    return SubsonicPlaylist.fromJson(data);
  }

  Future<void> updatePlaylist(
    String id, {
    String? name,
    String? comment,
    List<String>? songIdsToAdd,
    List<int>? songIndexesToRemove,
  }) async {
    await _send('PATCH', '/playlists/${Uri.encodeComponent(id)}', body: <String, dynamic>{
      if (name != null) 'name': name,
      if (comment != null) 'comment': comment,
      if (songIdsToAdd != null) 'songIdsToAdd': songIdsToAdd,
      if (songIndexesToRemove != null) 'songIndexesToRemove': songIndexesToRemove,
    });
  }

  Future<void> deletePlaylist(String id) async {
    await _send('DELETE', '/playlists/${Uri.encodeComponent(id)}');
  }

  /// Réécrit l'ordre des titres. `updatePlaylist` de Subsonic ne sait pas déplacer
  /// une entrée : on vide la playlist puis on la recompose dans le nouvel ordre,
  /// en deux appels pour que le serveur ne mélange pas retraits et ajouts.
  Future<void> reorderPlaylist(String id, List<String> orderedSongIds, int previousCount) async {
    final List<int> allIndexes =
        List<int>.generate(previousCount, (int i) => i, growable: false);
    await updatePlaylist(id, songIndexesToRemove: allIndexes);
    if (orderedSongIds.isNotEmpty) {
      await updatePlaylist(id, songIdsToAdd: orderedSongIds);
    }
  }

  // ------------------------------------------------------------------ queue

  Future<RemoteQueue> queue() async {
    final Map<String, dynamic> data = await _send('GET', '/queue');
    if (data.isEmpty) return RemoteQueue.empty;
    return RemoteQueue.fromJson(data);
  }

  Future<void> saveQueue({
    required List<String> ids,
    String? current,
    int? positionMs,
  }) async {
    await _send('PUT', '/queue', body: <String, dynamic>{
      'ids': ids,
      'current': current,
      'positionMs': positionMs,
    });
  }

  // ------------------------------------------------------------------- cast

  /// Jeton de courte duree (12 h) destine aux recepteurs Cast, qui ne portent
  /// ni cookie ni en-tete : il s'ajoute en `?auth=` sur les URL de flux/pochette.
  Future<String> castToken() async {
    final Map<String, dynamic> data = await _send('GET', '/auth/cast-token');
    return asRequiredString(data['token']);
  }

  /// URL de flux pour un recepteur Cast : absolue, MP3 force (lu par tous les
  /// appareils Cast), authentifiee par le jeton cast dedie.
  String castStreamUrl(String songId, String castToken) {
    return _castMediaUrl(
      '/stream/${Uri.encodeComponent(songId)}',
      castToken,
      <String, dynamic>{'format': 'mp3'},
    );
  }

  /// URL de pochette lisible par le recepteur Cast.
  String castCoverArtUrl(String artworkId, String castToken, {int size = 600}) {
    return _castMediaUrl(
      '/coverart/${Uri.encodeComponent(artworkId)}',
      castToken,
      <String, dynamic>{'size': size},
    );
  }

  String _castMediaUrl(String path, String castToken, [Map<String, dynamic>? query]) {
    final Map<String, dynamic> params = <String, dynamic>{...?query, 'auth': castToken};
    return _uri(path, params).toString();
  }

  // ----------------------------------------------------------- préférences

  /// Couleur d'accent liée au compte (`#RRGGBB`), ou `null` si jamais réglée.
  Future<String?> getAccentColor() async {
    final Map<String, dynamic> data = await _send('GET', '/preferences');
    return asString(data['accentColor']);
  }

  /// Enregistre la couleur d'accent du compte (suivie sur web et mobile).
  Future<void> setAccentColor(String accentColor) async {
    await _send('PUT', '/preferences', body: <String, dynamic>{'accentColor': accentColor});
  }

  void dispose() {
    _sessionLost.close();
    _http.close();
  }
}
