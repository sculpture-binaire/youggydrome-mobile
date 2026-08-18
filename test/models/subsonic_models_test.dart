import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:youggydrome_mobile/shared/models/search_result.dart';
import 'package:youggydrome_mobile/shared/models/subsonic_album.dart';
import 'package:youggydrome_mobile/shared/models/subsonic_artist.dart';
import 'package:youggydrome_mobile/shared/models/subsonic_playlist.dart';
import 'package:youggydrome_mobile/shared/models/subsonic_song.dart';

/// Extraits réels des réponses relayées par le BFF (protocole Subsonic 1.16.1).
Map<String, dynamic> decode(String source) => jsonDecode(source) as Map<String, dynamic>;

void main() {
  group('SubsonicAlbum', () {
    test('lit un album avec ses titres', () {
      final SubsonicAlbum album = SubsonicAlbum.fromJson(decode('''
        {
          "id": "al-1", "name": "3.6.3", "artist": "Indochine", "artistId": "ar-1",
          "coverArt": "al-1", "songCount": 12, "duration": 2549, "year": 2025,
          "genre": "Rock alternatif", "created": "2025-11-02T09:12:00Z",
          "starred": "2026-01-04T20:00:00Z",
          "song": [
            {"id": "s-1", "title": "3.6.3", "duration": 96, "track": 1},
            {"id": "s-2", "title": "La Belle et la Bête", "duration": 269, "track": 2}
          ]
        }'''));

      expect(album.name, '3.6.3');
      expect(album.artist, 'Indochine');
      expect(album.year, 2025);
      expect(album.starred, isTrue);
      expect(album.songs, hasLength(2));
      expect(album.songs.last.title, 'La Belle et la Bête');
      expect(album.artworkId, 'al-1');
    });

    test('retombe sur l’identifiant quand la pochette manque', () {
      final SubsonicAlbum album = SubsonicAlbum.fromJson(decode('{"id":"al-9","name":"X"}'));
      expect(album.artworkId, 'al-9');
      expect(album.songs, isEmpty);
      expect(album.starred, isFalse);
    });

    test('accepte le champ « album » des objets Child en guise de nom', () {
      final SubsonicAlbum album =
          SubsonicAlbum.fromJson(decode('{"id":"al-2","album":"Paradize"}'));
      expect(album.name, 'Paradize');
    });

    test('gère un titre unique sérialisé sans tableau', () {
      final SubsonicAlbum album = SubsonicAlbum.fromJson(decode('''
        {"id":"al-3","name":"Single","song":{"id":"s-9","title":"Le Baiser"}}'''));
      expect(album.songs, hasLength(1));
      expect(album.songs.single.title, 'Le Baiser');
    });
  });

  group('ArtistIndexEntry', () {
    test('aplatit l’index alphabétique de getArtists', () {
      final List<ArtistIndexEntry> index = ArtistIndexEntry.listFrom(jsonDecode('''
        [
          {"name": "I", "artist": [
            {"id": "ar-1", "name": "Indochine", "albumCount": 14},
            {"id": "ar-2", "name": "Interpol", "albumCount": 6}
          ]},
          {"name": "N", "artist": {"id": "ar-3", "name": "Nicola Sirkis", "albumCount": 1}}
        ]'''));

      expect(index, hasLength(2));
      expect(index.first.letter, 'I');
      expect(index.first.artists.map((SubsonicArtist a) => a.name),
          <String>['Indochine', 'Interpol']);
      expect(index.last.artists.single.name, 'Nicola Sirkis');
    });

    test('écarte les lettres sans artiste', () {
      expect(ArtistIndexEntry.listFrom(jsonDecode('[{"name":"Z"}]')), isEmpty);
    });
  });

  group('ArtistInfo', () {
    test('retire le HTML des biographies relayées', () {
      final ArtistInfo info = ArtistInfo.fromJson(decode('''
        {"biography": "Groupe <a href=\\"http://x\\">français</a> formé en 1981.",
         "largeImageUrl": "http://img/large.jpg",
         "similarArtist": [{"id":"1","name":"Placebo"}]}'''));
      expect(info.biography, 'Groupe français formé en 1981.');
      expect(info.largeImageUrl, 'http://img/large.jpg');
      expect(info.similarArtists, <String>['Placebo']);
    });
  });

  group('SubsonicPlaylist', () {
    test('lit les titres depuis « entry » et non « song »', () {
      final SubsonicPlaylist playlist = SubsonicPlaylist.fromJson(decode('''
        {
          "id": "pl-1", "name": "Mix Indochine", "songCount": 3, "duration": 700,
          "entry": [
            {"id":"s-1","title":"3e Sex","coverArt":"c1"},
            {"id":"s-2","title":"L’aventurier","coverArt":"c2"},
            {"id":"s-3","title":"Canary Bay","coverArt":"c1"}
          ]
        }'''));

      expect(playlist.entries, hasLength(3));
      expect(playlist.trackCount, 3);
      // La mosaïque déduplique les pochettes identiques.
      expect(playlist.mosaicArtworkIds, <String>['c1', 'c2']);
    });

    test('utilise songCount quand le détail n’est pas chargé', () {
      final SubsonicPlaylist playlist =
          SubsonicPlaylist.fromJson(decode('{"id":"pl-2","name":"Workout","songCount":30}'));
      expect(playlist.entries, isEmpty);
      expect(playlist.trackCount, 30);
    });
  });

  group('MixedContent', () {
    test('lit searchResult3 partiel sans lever', () {
      final MixedContent content = MixedContent.fromJson(decode('''
        {"album":[{"id":"al-1","name":"Wax"}]}'''));
      expect(content.albums, hasLength(1));
      expect(content.artists, isEmpty);
      expect(content.songs, isEmpty);
      expect(content.total, 1);
      expect(content.isEmpty, isFalse);
    });

    test('un objet vide donne un résultat vide', () {
      expect(MixedContent.fromJson(decode('{}')).isEmpty, isTrue);
    });
  });

  group('MusicFolder', () {
    test('détecte la bibliothèque de livres audio par son nom', () {
      expect(const MusicFolder(id: '2', name: 'Livres-Audio').isAudiobookLibrary, isTrue);
      expect(const MusicFolder(id: '3', name: 'Audiobooks').isAudiobookLibrary, isTrue);
      expect(const MusicFolder(id: '1', name: 'Musiques').isAudiobookLibrary, isFalse);
    });
  });

  group('RemoteQueue', () {
    test('résout l’index de reprise depuis l’identifiant courant', () {
      final RemoteQueue queue = RemoteQueue.fromJson(decode('''
        {
          "entry": [{"id":"s-1","title":"A"},{"id":"s-2","title":"B"}],
          "current": "s-2", "position": 92000
        }'''));
      expect(queue.currentIndex, 1);
      expect(queue.positionMs, 92000);
      expect(queue.isEmpty, isFalse);
    });

    test('retombe sur 0 quand la piste courante n’est plus dans la file', () {
      final RemoteQueue queue = RemoteQueue.fromJson(decode('''
        {"entry": [{"id":"s-1","title":"A"}], "current": "disparu"}'''));
      expect(queue.currentIndex, 0);
    });

    test('un playQueue absent donne une file vide', () {
      expect(RemoteQueue.fromJson(decode('{}')).isEmpty, isTrue);
    });
  });

  group('SubsonicSong', () {
    test('copyWith ne modifie que le favori', () {
      const SubsonicSong song = SubsonicSong(id: 's-1', title: 'Punker', duration: 180);
      final SubsonicSong starred = song.copyWith(starred: true);
      expect(starred.starred, isTrue);
      expect(starred.title, 'Punker');
      expect(starred.duration, 180);
    });

    test('titre de repli quand le champ manque', () {
      expect(SubsonicSong.fromJson(decode('{"id":"s-0"}')).title, 'Titre inconnu');
    });
  });

  group('SubsonicGenre', () {
    test('écarte les genres sans libellé', () {
      final List<SubsonicGenre> genres = SubsonicGenre.listFrom(jsonDecode('''
        [{"value":"Rock","songCount":120,"albumCount":9},{"songCount":3}]'''));
      expect(genres, hasLength(1));
      expect(genres.single.value, 'Rock');
      expect(genres.single.songCount, 120);
    });
  });
}
