import 'dart:io';
import 'dart:convert';
import 'package:archive/archive.dart';
import 'package:alignment_center/test_backup.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('backup preserves test files and excludes database, temp files and unrelated data', () async {
    final folder = await Directory.systemTemp.createTemp('backup-test-');
    try {
      final root = Directory('${folder.path}/root')..createSync();
      final originals = {
        'photos/capture-abc/photo.jpg': [1, 2, 3],
        'photos/capture-abc/reference-review-v1.json': utf8.encode('{}'),
        'reference_test_pdfs/reference-abc/referencias-teste.pdf': utf8.encode('%PDF-test'),
        'reference_test_pdfs/reference-abc/vehicle-v1.json': utf8.encode('{}'),
      };
      for (final entry in {...originals, 'reports.sqlite': [1], 'photos/capture-abc/other.tmp': [2]}.entries) {
        final file = File('${root.path}/${entry.key}');
        file.createSync(recursive: true);
        file.writeAsBytesSync(entry.value);
      }
      final result = exportTestBackup(BackupRequest(root.path, '${folder.path}/backup.zip'));
      expect(result.count, 4);
      final archive = ZipDecoder().decodeBytes(File(result.path).readAsBytesSync());
      expect(archive.map((e) => e.name).toSet(), {...originals.keys, 'manifest.json'});
      for (final entry in originals.entries) {
        final stored = archive.firstWhere((e) => e.name == entry.key);
        expect(stored.content, entry.value);
        expect(File('${root.path}/${entry.key}').readAsBytesSync(), entry.value);
      }
      final manifest = jsonDecode(utf8.decode(archive.firstWhere((e) => e.name == 'manifest.json').content));
      expect(manifest['version'], 1);
      expect(manifest['files'].length, 4);
    } finally {
      await folder.delete(recursive: true);
    }
  });

  test('empty or oversized archives fail without creating final ZIP', () async {
    final folder = await Directory.systemTemp.createTemp('backup-limit-');
    try {
      final output = '${folder.path}/backup.zip';
      expect(() => exportTestBackup(BackupRequest(folder.path, output)), throwsFormatException);
      final photo = File('${folder.path}/photos/capture-a/photo.jpg')..createSync(recursive: true);
      photo.writeAsBytesSync([1, 2, 3]);
      expect(() => exportTestBackup(BackupRequest(folder.path, output, maxBytes: 2)), throwsFormatException);
      expect(File(output).existsSync(), isFalse);
      expect(photo.readAsBytesSync(), [1, 2, 3]);
    } finally {
      await folder.delete(recursive: true);
    }
  });
}
