import 'dart:io';
import 'dart:typed_data';
import 'package:alignment_center/vehicle_identity.dart';
import 'package:alignment_center/reference_pdf_archive.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('optional identity normalizes plate search without inferring data', () {
    final id = VehicleIdentity.fromInput(' aa-00-bb ', 'Modelo Teste');
    expect(id.plate, 'AA-00-BB');
    expect(id.matches('aa00bb'), isTrue);
    expect(id.matches('AA 00 BB'), isTrue);
    expect(id.matches('modelo'), isTrue);
    expect(id.matches('ZZ99ZZ'), isFalse);
    expect(const VehicleIdentity().isEmpty, isTrue);
  });

  test('identity persists with PDF and legacy documents still open', () async {
    final dir = await Directory.systemTemp.createTemp('vehicle-test-');
    try {
      final store = ReferencePdfArchive(directory: () async => dir);
      final bytes = Uint8List.fromList('%PDF-test'.codeUnits);
      final legacy = await store.save(bytes);
      final tagged = await store.save(bytes, identity: VehicleIdentity.fromInput('AA-00-BB', 'Teste'));
      final reopened = ReferencePdfArchive(directory: () async => dir);
      expect((await reopened.identityFor(legacy)).isEmpty, isTrue);
      expect((await reopened.identityFor(tagged)).plate, 'AA-00-BB');
      expect(await tagged.readAsBytes(), bytes);
      expect((await reopened.list()).length, 2);
    } finally {
      await dir.delete(recursive: true);
    }
  });
}
