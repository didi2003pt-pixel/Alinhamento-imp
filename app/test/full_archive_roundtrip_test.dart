import 'dart:io';
import 'package:alignment_center/corghi_reference.dart';
import 'package:alignment_center/reference_draft_store.dart';
import 'package:alignment_center/reference_pdf.dart';
import 'package:alignment_center/reference_pdf_archive.dart';
import 'package:alignment_center/test_backup.dart';
import 'package:alignment_center/test_restore.dart';
import 'package:alignment_center/vehicle_identity.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'corghi_sample_regression_test.dart' as fixture;

void main() {
  test('restored archive reopens original PDF, identity, date and draft through app APIs', () async {
    final temp = await Directory.systemTemp.createTemp('full-backup-test-');
    try {
      final source = Directory('${temp.path}/source')..createSync();
      final photo = File('${source.path}/photos/capture-demo/photo.png')..createSync(recursive: true);
      final image = img.encodePng(img.Image(width: 640, height: 480));
      await photo.writeAsBytes(image);
      final rows = parseCorghiReference(fixture.lines, fixture.headers, fixture.sampleWords());
      final row = rows.first;
      final allowed = ReferenceDraftStore.keys(rows);
      final reviewed = <String, String?>{ReferenceDraftStore.key(row, 0): '+00.00°'};
      await ReferenceDraftStore(photo).save(reviewed, allowed);
      final identity = VehicleIdentity.fromInput('AA-00-BB', 'Veículo de demonstração');
      final date = DateTime.utc(2026, 11, 27, 21, 33);
      final bytes = await ReferencePdf.preview(rows: rows, reviewed: reviewed,
        date: date, identity: identity);
      final archive = ReferencePdfArchive(directory: () async =>
        Directory('${source.path}/reference_test_pdfs'));
      final pdf = await archive.save(bytes, identity: identity);
      await pdf.setLastModified(date);
      final zip = exportTestBackup(BackupRequest(source.path, '${temp.path}/copy.zip'));
      expect(zip.count, 4);

      final destination = Directory('${temp.path}/destination')..createSync();
      expect(restoreTestBackup(RestoreRequest(zip.path, destination.path)), 4);
      final reopened = ReferencePdfArchive(directory: () async =>
        Directory('${destination.path}/reference_test_pdfs'));
      final restoredPdf = (await reopened.list()).single;
      expect(await restoredPdf.readAsBytes(), bytes);
      expect((await restoredPdf.lastModified()).toUtc(), date);
      final restoredIdentity = await reopened.identityFor(restoredPdf);
      expect(restoredIdentity.plate, identity.plate);
      expect(restoredIdentity.vehicle, identity.vehicle);
      expect(restoredIdentity.matches('aa00bb'), isTrue);
      final restoredPhoto = Directory('${destination.path}/photos')
          .listSync(recursive: true).whereType<File>()
          .singleWhere((f) => f.path.endsWith('/photo.png'));
      expect(await restoredPhoto.readAsBytes(), image);
      expect(await ReferenceDraftStore(restoredPhoto).load(allowed), reviewed);

      // Restored folders must themselves be included in the next export.
      final second = exportTestBackup(BackupRequest(destination.path, '${temp.path}/copy2.zip'));
      expect(second.count, 4);
      final third = Directory('${temp.path}/third')..createSync();
      expect(restoreTestBackup(RestoreRequest(second.path, third.path)), 4);
      final thirdArchive = ReferencePdfArchive(directory: () async =>
        Directory('${third.path}/reference_test_pdfs'));
      expect(await (await thirdArchive.list()).single.readAsBytes(), bytes);
      expect(await pdf.readAsBytes(), bytes);
      expect(await photo.readAsBytes(), image);
    } finally {
      await temp.delete(recursive: true);
    }
  });
}
