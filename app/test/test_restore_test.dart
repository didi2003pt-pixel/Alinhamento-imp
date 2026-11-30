import 'dart:io';
import 'package:archive/archive.dart';
import 'package:alignment_center/test_backup.dart';
import 'package:alignment_center/test_restore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('round trip restores bytes and never overwrites existing captures', () async {
    final temp = await Directory.systemTemp.createTemp('restore-test-');
    try {
      final origin = Directory('${temp.path}/origin')..createSync();
      final photo = File('${origin.path}/photos/capture-a/photo.jpg')..createSync(recursive: true);
      photo.writeAsBytesSync([1, 2, 3]);
      final pdf = File('${origin.path}/reference_test_pdfs/reference-a/referencias-teste.pdf')..createSync(recursive: true);
      pdf.writeAsStringSync('%PDF-test');
      final zip = exportTestBackup(BackupRequest(origin.path, '${temp.path}/copy.zip'));
      final root = Directory('${temp.path}/destination')..createSync();
      final existing = File('${root.path}/photos/capture-a/photo.jpg')..createSync(recursive: true);
      existing.writeAsBytesSync([9]);
      expect(restoreTestBackup(RestoreRequest(zip.path, root.path)), 2);
      expect(existing.readAsBytesSync(), [9]);
      final photos = Directory('${root.path}/photos').listSync(recursive: true).whereType<File>();
      expect(photos.any((f) => f.readAsBytesSync().join(',') == '1,2,3'), isTrue);
      final pdfs = Directory('${root.path}/reference_test_pdfs').listSync(recursive: true).whereType<File>();
      expect(pdfs.single.readAsStringSync(), '%PDF-test');
      expect(restoreTestBackup(RestoreRequest(zip.path, root.path)), 2);
      expect(existing.readAsBytesSync(), [9]);
    } finally {
      await temp.delete(recursive: true);
    }
  });

  test('rejects unsafe path and tampered backup before modifying destination', () async {
    final temp = await Directory.systemTemp.createTemp('restore-invalid-');
    try {
      final root = Directory('${temp.path}/destination')..createSync();
      final bad = Archive()..addFile(ArchiveFile('../outside.txt', 1, [1]));
      final path = '${temp.path}/invalid.zip';
      File(path).writeAsBytesSync(ZipEncoder().encode(bad));
      expect(() => restoreTestBackup(RestoreRequest(path, root.path)), throwsFormatException);
      final origin = Directory('${temp.path}/origin')..createSync();
      final photo = File('${origin.path}/photos/capture-a/photo.jpg')..createSync(recursive: true);
      photo.writeAsBytesSync([1, 2, 3]);
      final zip = exportTestBackup(BackupRequest(origin.path, '${temp.path}/copy.zip'));
      final original = ZipDecoder().decodeBytes(File(zip.path).readAsBytesSync());
      final altered = Archive();
      for (final entry in original) {
        altered.addFile(entry.name == 'manifest.json' ? entry : ArchiveFile(entry.name, 3, [3, 2, 1]));
      }
      File(path).writeAsBytesSync(ZipEncoder().encode(altered));
      expect(() => restoreTestBackup(RestoreRequest(path, root.path)), throwsFormatException);
      expect(root.listSync(), isEmpty);
    } finally {
      await temp.delete(recursive: true);
    }
  });
}
