import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mission_map_sandbox/services/file_save.dart';

void main() {
  group('safeFileName', () {
    test('keeps a normal json name', () {
      expect(safeFileName('map.json'), 'map.json');
    });

    test('adds the extension when missing', () {
      expect(safeFileName('map'), 'map.json');
    });

    test('strips directory components', () {
      expect(safeFileName('../../etc/passwd.json'), 'passwd.json');
      expect(safeFileName(r'C:\temp\map.json'), 'map.json');
    });

    test('replaces unsafe characters', () {
      expect(safeFileName('a b:c?.json'), 'a-b-c-.json');
    });

    test('falls back when nothing survives', () {
      expect(safeFileName('///'), 'mission-map.json');
      expect(safeFileName(''), 'mission-map.json');
    });
  });

  group('saveTextFile', () {
    late Directory tempDir;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('mission-map-test-');
    });

    tearDown(() {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });

    test('writes the content and reports the path', () async {
      final outcome = await saveTextFile(
        fileName: 'map.json',
        content: '{"a":1}',
        directoryPath: tempDir.path,
      );
      expect(outcome.success, isTrue, reason: outcome.message);
      expect(outcome.path, isNotNull);
      final file = File(outcome.path!);
      expect(file.existsSync(), isTrue);
      expect(file.readAsStringSync(), '{"a":1}');
      expect(outcome.message, contains(file.path));
    });

    test('written content is still valid JSON', () async {
      final payload = const JsonEncoder.withIndent('  ')
          .convert({'schemaVersion': 1, 'name': 'Test'});
      final outcome = await saveTextFile(
        fileName: 'round-trip.json',
        content: payload,
        directoryPath: tempDir.path,
      );
      final decoded = jsonDecode(File(outcome.path!).readAsStringSync());
      expect(decoded['name'], 'Test');
    });

    test('creates a missing directory', () async {
      final nested = '${tempDir.path}/a/b/c';
      final outcome = await saveTextFile(
        fileName: 'deep.json',
        content: 'x',
        directoryPath: nested,
      );
      expect(outcome.success, isTrue, reason: outcome.message);
      expect(Directory(nested).existsSync(), isTrue);
    });

    test('never overwrites: a second save gets a numbered name', () async {
      final first = await saveTextFile(
        fileName: 'map.json',
        content: 'one',
        directoryPath: tempDir.path,
      );
      final second = await saveTextFile(
        fileName: 'map.json',
        content: 'two',
        directoryPath: tempDir.path,
      );
      expect(second.path, isNot(first.path));
      expect(second.path, endsWith('map-2.json'));
      expect(File(first.path!).readAsStringSync(), 'one');
      expect(File(second.path!).readAsStringSync(), 'two');
    });

    test('sanitises the requested file name', () async {
      final outcome = await saveTextFile(
        fileName: '../escape.json',
        content: 'x',
        directoryPath: tempDir.path,
      );
      expect(outcome.path, endsWith('escape.json'));
      expect(outcome.path, startsWith(tempDir.path));
    });

    test('reports failure instead of throwing on an unwritable path', () async {
      final outcome = await saveTextFile(
        fileName: 'map.json',
        content: 'x',
        directoryPath: '/dev/null/nope',
      );
      expect(outcome.success, isFalse);
      expect(outcome.message, isNotEmpty);
      expect(outcome.path, isNull);
    });
  });
}
