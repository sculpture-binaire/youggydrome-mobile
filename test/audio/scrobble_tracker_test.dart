import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:youggydrome_mobile/shared/api/api_client.dart';
import 'package:youggydrome_mobile/shared/audio/scrobble_tracker.dart';

class MockApiClient extends Mock implements ApiClient {}

MediaItem item(String songId, {Duration? duration}) {
  return MediaItem(
    id: 'https://server/api/v1/stream/$songId',
    title: 'Titre $songId',
    duration: duration,
    extras: <String, dynamic>{'songId': songId},
  );
}

void main() {
  late MockApiClient api;
  late StreamController<MediaItem?> tracks;
  late StreamController<Duration> positions;
  late ScrobbleTracker tracker;

  setUp(() {
    api = MockApiClient();
    tracks = StreamController<MediaItem?>();
    positions = StreamController<Duration>();
    when(() => api.scrobble(any(), submission: any(named: 'submission')))
        .thenAnswer((_) async {});
    tracker = ScrobbleTracker(
      api: api,
      trackChanges: tracks.stream,
      positions: positions.stream,
    )..start();
  });

  tearDown(() async {
    await tracker.dispose();
    await tracks.close();
    await positions.close();
  });

  /// Laisse les écouteurs de flux traiter les événements émis.
  Future<void> settle() => Future<void>.delayed(Duration.zero);

  test('annonce la lecture dès le changement de piste', () async {
    tracks.add(item('s-1', duration: const Duration(minutes: 4)));
    await settle();

    verify(() => api.scrobble('s-1', submission: false)).called(1);
    verifyNever(() => api.scrobble('s-1', submission: true));
  });

  test('comptabilise le titre à la moitié de sa durée', () async {
    tracks.add(item('s-1', duration: const Duration(minutes: 4)));
    await settle();

    positions.add(const Duration(minutes: 1));
    await settle();
    verifyNever(() => api.scrobble('s-1', submission: true));

    positions.add(const Duration(minutes: 2, seconds: 1));
    await settle();
    verify(() => api.scrobble('s-1', submission: true)).called(1);
  });

  test('ne comptabilise qu’une fois, même après un retour en arrière', () async {
    tracks.add(item('s-1', duration: const Duration(minutes: 4)));
    await settle();

    positions.add(const Duration(minutes: 2, seconds: 30));
    positions.add(const Duration(seconds: 10));
    positions.add(const Duration(minutes: 3));
    await settle();

    verify(() => api.scrobble('s-1', submission: true)).called(1);
  });

  test('plafonne le seuil à quatre minutes pour les longs titres', () async {
    tracks.add(item('s-long', duration: const Duration(minutes: 30)));
    await settle();

    positions.add(const Duration(minutes: 4, seconds: 1));
    await settle();

    verify(() => api.scrobble('s-long', submission: true)).called(1);
  });

  test('utilise le plafond quand la durée est inconnue', () async {
    tracks.add(item('s-2'));
    await settle();

    positions.add(const Duration(minutes: 3));
    await settle();
    verifyNever(() => api.scrobble('s-2', submission: true));

    positions.add(const Duration(minutes: 4, seconds: 1));
    await settle();
    verify(() => api.scrobble('s-2', submission: true)).called(1);
  });

  test('réarme le compteur au titre suivant', () async {
    tracks.add(item('s-1', duration: const Duration(minutes: 2)));
    await settle();
    positions.add(const Duration(minutes: 1, seconds: 5));
    await settle();

    tracks.add(item('s-2', duration: const Duration(minutes: 2)));
    await settle();
    verify(() => api.scrobble('s-2', submission: false)).called(1);

    positions.add(const Duration(minutes: 1, seconds: 5));
    await settle();
    verify(() => api.scrobble('s-2', submission: true)).called(1);
  });

  test('un échec réseau ne remonte pas jusqu’au lecteur', () async {
    when(() => api.scrobble(any(), submission: any(named: 'submission')))
        .thenThrow(ApiException('Serveur injoignable.'));

    tracks.add(item('s-1', duration: const Duration(minutes: 2)));
    await settle();
    positions.add(const Duration(minutes: 1, seconds: 5));
    await settle();

    // Aucune exception ne doit s'échapper : le test échouerait sinon.
    verify(() => api.scrobble('s-1', submission: false)).called(1);
  });

  test('l’arrêt de la lecture ne déclenche aucun scrobble', () async {
    tracks.add(null);
    await settle();

    verifyNever(() => api.scrobble(any(), submission: any(named: 'submission')));
  });
}
