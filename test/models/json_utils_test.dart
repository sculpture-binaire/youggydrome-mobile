import 'package:flutter_test/flutter_test.dart';
import 'package:youggydrome_mobile/shared/models/json_utils.dart';

void main() {
  group('asMapList', () {
    test('rend une liste vide quand la clé est absente', () {
      expect(asMapList(null), isEmpty);
    });

    test('encapsule un objet unique sérialisé sans tableau', () {
      final List<Map<String, dynamic>> result = asMapList(<String, dynamic>{'id': '1'});
      expect(result, hasLength(1));
      expect(result.first['id'], '1');
    });

    test('convertit un tableau d’objets', () {
      final List<Map<String, dynamic>> result = asMapList(<dynamic>[
        <String, dynamic>{'id': '1'},
        <String, dynamic>{'id': '2'},
      ]);
      expect(result.map((Map<String, dynamic> e) => e['id']), <String>['1', '2']);
    });

    test('ignore les éléments non-objets', () {
      expect(asMapList(<dynamic>['texte', 42]), isEmpty);
    });

    test('ignore les types inattendus', () {
      expect(asMapList('texte'), isEmpty);
      expect(asMapList(7), isEmpty);
    });
  });

  group('asInt', () {
    test('accepte les entiers, les chaînes et les décimaux', () {
      expect(asInt(42), 42);
      expect(asInt('42'), 42);
      expect(asInt('42.6'), 43);
      expect(asInt(42.4), 42);
    });

    test('rend null sur une valeur non numérique', () {
      expect(asInt('abc'), isNull);
      expect(asInt(null), isNull);
    });
  });

  group('asString', () {
    test('traite la chaîne vide comme absente', () {
      expect(asString(''), isNull);
    });

    test('convertit les nombres en chaîne', () {
      expect(asString(12), '12');
    });
  });

  group('asStarred', () {
    test('toute date non vide vaut « aimé »', () {
      expect(asStarred('2026-08-06T10:00:00Z'), isTrue);
    });

    test('null, false et chaîne vide valent « non aimé »', () {
      expect(asStarred(null), isFalse);
      expect(asStarred(false), isFalse);
      expect(asStarred(''), isFalse);
    });
  });

  group('asBool', () {
    test('accepte booléens, chaînes et nombres', () {
      expect(asBool(true), isTrue);
      expect(asBool('true'), isTrue);
      expect(asBool('TRUE'), isTrue);
      expect(asBool(1), isTrue);
      expect(asBool(0), isFalse);
      expect(asBool(null), isFalse);
    });
  });
}
