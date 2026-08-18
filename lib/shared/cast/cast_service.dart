import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/services.dart';

import 'cast_models.dart';

/// Enveloppe fine des canaux de plateforme Cast (Android natif).
///
/// Toutes les commandes sont sans effet hors Android (iOS non cible) : les
/// exceptions MissingPlugin sont absorbees pour ne jamais faire planter l'app.
class CastService {
  static const MethodChannel _methods = MethodChannel('youggydrome/cast');
  static const EventChannel _events = EventChannel('youggydrome/cast/events');

  bool get isSupported => Platform.isAndroid;

  /// Flux d'evenements natifs, chacun portant une cle `type`.
  Stream<Map<String, dynamic>> events() {
    if (!isSupported) return const Stream<Map<String, dynamic>>.empty();
    return _events.receiveBroadcastStream().map((dynamic event) {
      final Map<dynamic, dynamic> raw = event as Map<dynamic, dynamic>;
      return raw.map((dynamic k, dynamic v) => MapEntry<String, dynamic>(k.toString(), v));
    });
  }

  Future<T?> _call<T>(String method, [Map<String, dynamic>? args]) async {
    if (!isSupported) return null;
    try {
      return await _methods.invokeMethod<T>(method, args);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  Future<bool> initialize() async => (await _call<bool>('initialize')) ?? false;

  Future<void> startDiscovery() => _call<void>('startDiscovery');
  Future<void> stopDiscovery() => _call<void>('stopDiscovery');

  Future<void> selectRoute(String routeId) =>
      _call<void>('selectRoute', <String, dynamic>{'routeId': routeId});

  Future<void> endSession() => _call<void>('endSession');

  Future<void> loadQueue({
    required List<CastTrack> tracks,
    required int startIndex,
    required int startAtMs,
  }) {
    return _call<void>('loadQueue', <String, dynamic>{
      'items': tracks.map((CastTrack t) => t.toMap()).toList(growable: false),
      'startIndex': startIndex,
      'startAtMs': startAtMs,
    });
  }

  Future<void> play() => _call<void>('play');
  Future<void> pause() => _call<void>('pause');
  Future<void> seek(int positionMs) =>
      _call<void>('seek', <String, dynamic>{'positionMs': positionMs});
  Future<void> next() => _call<void>('next');
  Future<void> previous() => _call<void>('previous');
  Future<void> setVolume(double volume) =>
      _call<void>('setVolume', <String, dynamic>{'volume': volume});
  Future<void> stop() => _call<void>('stop');

  /// Convertit un evenement `routes` natif en liste typee.
  static List<CastDevice> parseRoutes(dynamic raw) {
    if (raw is! List) return const <CastDevice>[];
    return raw
        .whereType<Map<dynamic, dynamic>>()
        .map((Map<dynamic, dynamic> r) => CastDevice(
              id: (r['id'] ?? '').toString(),
              name: (r['name'] ?? 'Appareil').toString(),
              description: (r['description'] ?? '').toString(),
            ))
        .where((CastDevice d) => d.id.isNotEmpty)
        .toList(growable: false);
  }
}