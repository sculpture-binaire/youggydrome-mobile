import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:youggydrome_mobile/shared/api/api_client.dart';
import 'package:youggydrome_mobile/shared/data/library_scope.dart';
import 'package:youggydrome_mobile/shared/models/search_result.dart';

class MockApiClient extends Mock implements ApiClient {}

void main() {
  late MockApiClient api;
  late LibraryScope scope;

  setUp(() {
    api = MockApiClient();
    scope = LibraryScope(api);
  });

  test('isole la bibliothèque musicale quand les livres audio coexistent', () async {
    when(() => api.musicFolders()).thenAnswer((_) async => const <MusicFolder>[
          MusicFolder(id: '1', name: 'Musiques'),
          MusicFolder(id: '2', name: 'Livres-Audio'),
        ]);

    expect(await scope.musicFolderId(), '1');
    expect(await scope.audiobookFolderId(), '2');
  });

  test('ne filtre pas quand il n’y a qu’une bibliothèque', () async {
    when(() => api.musicFolders()).thenAnswer(
      (_) async => const <MusicFolder>[MusicFolder(id: '1', name: 'Musiques')],
    );

    expect(await scope.musicFolderId(), isNull);
    expect(await scope.audiobookFolderId(), isNull);
  });

  test('met le résultat en cache : un seul appel réseau', () async {
    when(() => api.musicFolders()).thenAnswer((_) async => const <MusicFolder>[
          MusicFolder(id: '1', name: 'Musiques'),
          MusicFolder(id: '2', name: 'Livres-Audio'),
        ]);

    await scope.musicFolderId();
    await scope.musicFolderId();
    await scope.audiobookFolderId();

    verify(() => api.musicFolders()).called(1);
  });

  test('un échec réseau ne bloque pas : on repart sans filtre', () async {
    when(() => api.musicFolders()).thenThrow(ApiException('Serveur injoignable.'));

    expect(await scope.musicFolderId(), isNull);
  });

  test('reset force une nouvelle résolution après changement de compte', () async {
    when(() => api.musicFolders()).thenAnswer((_) async => const <MusicFolder>[
          MusicFolder(id: '1', name: 'Musiques'),
          MusicFolder(id: '2', name: 'Livres-Audio'),
        ]);

    await scope.musicFolderId();
    scope.reset();
    await scope.musicFolderId();

    verify(() => api.musicFolders()).called(2);
  });
}
