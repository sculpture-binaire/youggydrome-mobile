import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:youggydrome_mobile/features/album/presentation/bloc/album_cubit.dart';
import 'package:youggydrome_mobile/shared/api/api_client.dart';
import 'package:youggydrome_mobile/shared/models/subsonic_album.dart';

class MockApiClient extends Mock implements ApiClient {}

const SubsonicAlbum plainAlbum = SubsonicAlbum(id: 'al-1', name: 'Paradize');

void main() {
  late MockApiClient api;

  setUp(() {
    api = MockApiClient();
  });

  blocTest<AlbumCubit, AlbumState>(
    'charge le détail de l’album',
    build: () {
      when(() => api.album('al-1')).thenAnswer((_) async => plainAlbum);
      return AlbumCubit(api: api, albumId: 'al-1');
    },
    act: (AlbumCubit cubit) => cubit.load(),
    expect: () => <Matcher>[
      isA<AlbumState>().having((AlbumState s) => s.status, 'statut', AlbumStatus.loading),
      isA<AlbumState>()
          .having((AlbumState s) => s.status, 'statut', AlbumStatus.ready)
          .having((AlbumState s) => s.album?.name, 'nom', 'Paradize'),
    ],
  );

  blocTest<AlbumCubit, AlbumState>(
    'remonte le message du serveur en cas d’échec',
    build: () {
      when(() => api.album('al-1')).thenThrow(ApiException('Album introuvable.'));
      return AlbumCubit(api: api, albumId: 'al-1');
    },
    act: (AlbumCubit cubit) => cubit.load(),
    skip: 1,
    expect: () => <Matcher>[
      isA<AlbumState>()
          .having((AlbumState s) => s.status, 'statut', AlbumStatus.failed)
          .having((AlbumState s) => s.errorMessage, 'erreur', 'Album introuvable.'),
    ],
  );

  blocTest<AlbumCubit, AlbumState>(
    'le favori est appliqué immédiatement puis confirmé',
    build: () {
      when(() => api.album('al-1')).thenAnswer((_) async => plainAlbum);
      when(() => api.setStarred(starred: true, albumId: 'al-1')).thenAnswer((_) async {});
      return AlbumCubit(api: api, albumId: 'al-1');
    },
    act: (AlbumCubit cubit) async {
      await cubit.load();
      await cubit.toggleFavorite();
    },
    skip: 2,
    expect: () => <Matcher>[
      isA<AlbumState>().having((AlbumState s) => s.album?.starred, 'aimé', isTrue),
    ],
    verify: (AlbumCubit cubit) {
      verify(() => api.setStarred(starred: true, albumId: 'al-1')).called(1);
    },
  );

  blocTest<AlbumCubit, AlbumState>(
    'le favori est annulé si le serveur refuse',
    build: () {
      when(() => api.album('al-1')).thenAnswer((_) async => plainAlbum);
      when(() => api.setStarred(starred: true, albumId: 'al-1'))
          .thenThrow(ApiException('Écriture refusée.'));
      return AlbumCubit(api: api, albumId: 'al-1');
    },
    act: (AlbumCubit cubit) async {
      await cubit.load();
      await cubit.toggleFavorite();
    },
    skip: 2,
    expect: () => <Matcher>[
      isA<AlbumState>().having((AlbumState s) => s.album?.starred, 'aimé', isTrue),
      isA<AlbumState>()
          .having((AlbumState s) => s.album?.starred, 'aimé', isFalse)
          .having((AlbumState s) => s.errorMessage, 'erreur', 'Écriture refusée.'),
    ],
  );

  blocTest<AlbumCubit, AlbumState>(
    'sans album chargé, la bascule de favori est sans effet',
    build: () => AlbumCubit(api: api, albumId: 'al-1'),
    act: (AlbumCubit cubit) => cubit.toggleFavorite(),
    expect: () => <Matcher>[],
    verify: (AlbumCubit cubit) {
      verifyNever(() => api.setStarred(
            starred: any(named: 'starred'),
            albumId: any(named: 'albumId'),
          ));
    },
  );
}
