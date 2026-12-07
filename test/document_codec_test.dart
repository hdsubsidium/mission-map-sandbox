import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mission_map_sandbox/models/map_document.dart';
import 'package:mission_map_sandbox/models/vec2.dart';
import 'package:mission_map_sandbox/models/waypoint.dart';
import 'package:mission_map_sandbox/services/document_codec.dart';

void main() {
  group('encode', () {
    test('produces valid, pretty JSON with the schema version', () {
      final text = DocumentCodec.encode(MapDocument.sample());
      final decoded = jsonDecode(text) as Map<String, dynamic>;
      expect(decoded['schemaVersion'], MapDocument.schemaVersion);
      expect(decoded['app'], MapDocument.appTag);
      expect(text, contains('\n'));
      expect(text.trimLeft(), startsWith('{'));
    });

    test('is deterministic for the same document', () {
      final doc = MapDocument.sample();
      expect(DocumentCodec.encode(doc), DocumentCodec.encode(doc));
    });

    test('round trips through decode', () {
      final doc = MapDocument.sample();
      expect(DocumentCodec.decode(DocumentCodec.encode(doc)), doc);
    });

    test('an empty document round trips', () {
      final doc = MapDocument.empty();
      expect(DocumentCodec.decode(DocumentCodec.encode(doc)), doc);
    });
  });

  group('decode', () {
    test('tolerates surrounding whitespace', () {
      final text = '  \n ${DocumentCodec.encode(MapDocument.empty())}\n\n';
      expect(() => DocumentCodec.decode(text), returnsNormally);
    });

    test('rejects an empty string with a readable message', () {
      expect(
        () => DocumentCodec.decode('   '),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('empty'),
          ),
        ),
      );
    });

    test('rejects text that is not JSON', () {
      expect(
        () => DocumentCodec.decode('not json at all'),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('not valid JSON'),
          ),
        ),
      );
    });

    test('rejects a JSON array', () {
      expect(
        () => DocumentCodec.decode('[]'),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('object'),
          ),
        ),
      );
    });

    test('propagates schema errors from the document parser', () {
      expect(
        () => DocumentCodec.decode('{"schemaVersion": 7}'),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('schema version'),
          ),
        ),
      );
    });
  });

  group('suggestedFileName', () {
    test('slugifies the document name', () {
      expect(
        DocumentCodec.suggestedFileName(MapDocument.sample()),
        'kestrel-basin-field-survey.json',
      );
    });

    test('collapses punctuation and whitespace runs', () {
      final doc = MapDocument.empty().copyWith(name: '  A  /  B  ++  C  ');
      expect(DocumentCodec.suggestedFileName(doc), 'a-b-c.json');
    });

    test('falls back when the name has nothing usable', () {
      final doc = MapDocument.empty().copyWith(name: '— —');
      expect(DocumentCodec.suggestedFileName(doc), 'mission-map.json');
    });

    test('never produces path separators or leading dashes', () {
      final doc = MapDocument.empty().copyWith(name: '../../etc/passwd');
      final name = DocumentCodec.suggestedFileName(doc);
      expect(name, isNot(contains('/')));
      expect(name, isNot(contains('..')));
      expect(name, endsWith('.json'));
      expect(name.startsWith('-'), isFalse);
    });
  });

  group('encodeSummary', () {
    test('lists the route legs and totals readably', () {
      final doc = MapDocument(
        name: 'Test map',
        width: 1000,
        height: 1000,
        waypoints: [
          Waypoint(id: 'a', label: 'A', position: const Vec2(0, 0)),
          Waypoint(id: 'b', label: 'B', position: const Vec2(0, 300)),
        ],
        zones: const [],
      );
      final summary = DocumentCodec.encodeSummary(doc);
      expect(summary, contains('A → B'));
      expect(summary, contains('300 m'));
      expect(summary, contains('Test map'));
    });
  });
}
