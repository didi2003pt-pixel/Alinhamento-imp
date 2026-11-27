import 'dart:io';
import 'dart:typed_data';
import 'package:alignment_center/reference_pdf_archive.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('archive preserves independent PDF snapshots and reopens exact bytes', () async {
    final dir = await Directory.systemTemp.createTemp('reference-archive-test-');
    try {
      final archive = ReferencePdfArchive(directory: () async => dir);
      expect(await archive.list(), isEmpty);
      final a = Uint8List.fromList('%PDF-test-a'.codeUnits);
      final b = Uint8List.fromList('%PDF-test-b'.codeUnits);
      final first = await archive.save(a);
      final second = await archive.save(b);
      expect(first.path, isNot(second.path));
      expect(await first.readAsBytes(), a);
      expect(await second.readAsBytes(), b);
      expect((await ReferencePdfArchive(directory: () async => dir).list()).length, 2);
      await expectLater(archive.save(Uint8List.fromList([1, 2])), throwsFormatException);
      expect((await archive.list()).length, 2);
    } finally {
      await dir.delete(recursive: true);
    }
  });
}
