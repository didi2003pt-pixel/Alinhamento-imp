import 'dart:io';
import 'package:alignment_center/workshop_profile.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('workshop lines are trimmed, bounded and survive reopening', () async {
    final folder = await Directory.systemTemp.createTemp('workshop-');
    try {
      final profile = WorkshopProfile(directory: () async => folder);
      expect(await profile.load(), isEmpty);
      await profile.save('  Rua A  \n\nTel. 1\n${'x' * 90}\nquatro\ncinco');
      final lines = await WorkshopProfile(directory: () async => folder).load();
      expect(lines, hasLength(4));
      expect(lines.first, 'Rua A');
      expect(lines[2].length, WorkshopProfile.maxLength);
      expect(lines, isNot(contains('cinco')));
    } finally {
      await folder.delete(recursive: true);
    }
  });
}
