import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:youggydrome_mobile/features/home/data/home_repository.dart';
import 'package:youggydrome_mobile/features/home/presentation/bloc/home_cubit.dart';
import 'package:youggydrome_mobile/shared/api/api_client.dart';
import 'package:youggydrome_mobile/shared/models/subsonic_album.dart';

class MockHomeRepository extends Mock implements HomeRepository {}

const SubsonicAlbum album = SubsonicAlbum(id: 'al-1', name: 'Wax');

void main() {
  late MockHomeRepository repository;

  setUp(() {
    repository = MockHomeRepository();
  });

  void stubAll({
    List<SubsonicAlbum>? newest,
    List<SubsonicAlbum>? recent,
    List<HomeMix>? mixes,
  }) {
    when(() => repository.newestAlbums()).thenAnswer(
      (_) async => newest ?? const <SubsonicAlbum>[album],
    );
    when(() => repository.recentlyPlayedAlbums()).thenAnswer(
      (_) async => recent ?? const <SubsonicAlbum>[album],
    );
    when(() => repository.mixes()).thenAnswer(
      (_) async =>
          mixes ??
          const <HomeMix>[
            HomeMix(label: 'Mix Découverte', subtitle: '…', gradientIndex: 0),
          ],
    );
  }

  blocTest<HomeCubit, HomeState>(
    'charge les trois sections en parallèle',
    build: () {
      stubAll();
      return HomeCubit(repository);
    },
    act: (HomeCubit cubit) => cubit.load(),
    expect: () => <Matcher>[
      isA<HomeState>().having((HomeState s) => s.status, 'statut', SectionStatus.loading),
      isA<HomeState>()
          .having((HomeState s) => s.status, 'statut', SectionStatus.ready)
          .having((HomeState s) => s.newest, 'récents', hasLength(1))
          .having((HomeState s) => s.recent, 'écoutés', hasLength(1))
          .having((HomeState s) => s.mixes, 'mixes', hasLength(1)),
    ],
  );

  blocTest<HomeCubit, HomeState>(
    'une section en échec n’empêche pas les autres de s’afficher',
    build: () {
      stubAll();
      when(() => repository.mixes()).thenThrow(ApiException('Genres indisponibles.'));
      return HomeCubit(repository);
    },
    act: (HomeCubit cubit) => cubit.load(),
    skip: 1,
    expect: () => <Matcher>[
      isA<HomeState>()
          .having((HomeState s) => s.status, 'statut', SectionStatus.ready)
          .having((HomeState s) => s.newest, 'récents', hasLength(1))
          .having((HomeState s) => s.mixes, 'mixes', isEmpty)
          .having((HomeState s) => s.errorMessage, 'erreur', isNull),
    ],
  );

  blocTest<HomeCubit, HomeState>(
    'signale une erreur globale seulement si tout échoue',
    build: () {
      when(() => repository.newestAlbums()).thenThrow(ApiException('KO'));
      when(() => repository.recentlyPlayedAlbums()).thenThrow(ApiException('KO'));
      when(() => repository.mixes()).thenThrow(ApiException('KO'));
      return HomeCubit(repository);
    },
    act: (HomeCubit cubit) => cubit.load(),
    skip: 1,
    expect: () => <Matcher>[
      isA<HomeState>()
          .having((HomeState s) => s.status, 'statut', SectionStatus.failed)
          .having((HomeState s) => s.errorMessage, 'erreur', 'Serveur injoignable.')
          .having((HomeState s) => s.isEmpty, 'vide', isTrue),
    ],
  );
}
