import 'package:audio_service/audio_service.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rxdart/rxdart.dart';
import 'package:youggydrome_mobile/shared/api/api_client.dart';
import 'package:youggydrome_mobile/shared/audio/youggy_audio_handler.dart';
import 'package:youggydrome_mobile/shared/cast/cast_cubit.dart';
import 'package:youggydrome_mobile/shared/cast/cast_service.dart';

class MockCastService extends Mock implements CastService {}

class MockApiClient extends Mock implements ApiClient {}

class FakeAudioHandler extends Mock implements YouggyAudioHandler {
  final BehaviorSubject<List<MediaItem>> _queue =
      BehaviorSubject<List<MediaItem>>.seeded(const <MediaItem>[]);

  @override
  BehaviorSubject<List<MediaItem>> get queue => _queue;
}

void main() {
  late MockCastService service;
  late FakeAudioHandler handler;
  late MockApiClient api;

  setUp(() {
    service = MockCastService();
    handler = FakeAudioHandler();
    api = MockApiClient();
    when(() => service.isSupported).thenReturn(true);
    when(() => service.events()).thenAnswer((_) => const Stream<Map<String, dynamic>>.empty());
  });

  blocTest<CastCubit, CastState>(
    'un appareil compatible Cast ouvre l’accès au sélecteur',
    build: () {
      when(() => service.initialize()).thenAnswer((_) async => true);
      return CastCubit(service: service, handler: handler, api: api);
    },
    wait: const Duration(milliseconds: 10),
    expect: () => <Matcher>[
      isA<CastState>().having((CastState s) => s.supported, 'Cast utilisable', isTrue),
    ],
  );

  blocTest<CastCubit, CastState>(
    'sans services Google Play, le sélecteur reste fermé',
    build: () {
      when(() => service.initialize()).thenAnswer((_) async => false);
      return CastCubit(service: service, handler: handler, api: api);
    },
    wait: const Duration(milliseconds: 10),
    expect: () => <Matcher>[],
  );

  blocTest<CastCubit, CastState>(
    'hors Android, aucune initialisation n’est tentée',
    build: () {
      when(() => service.isSupported).thenReturn(false);
      return CastCubit(service: service, handler: handler, api: api);
    },
    wait: const Duration(milliseconds: 10),
    expect: () => <Matcher>[],
    verify: (CastCubit _) {
      verifyNever(() => service.initialize());
    },
  );

  test('l’état Cast distingue « utilisable » de « appareil visible »', () {
    const CastState state = CastState(supported: true);
    expect(state.supported, isTrue);
    expect(state.isAvailable, isFalse);
    expect(state.isConnected, isFalse);
  });
}
