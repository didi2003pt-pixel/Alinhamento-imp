import 'dart:io';
import 'package:alignment_center/corghi_reference.dart';
import 'package:alignment_center/ocr_preprocess.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  test('alternate contrast targets missing cells first and leaves clear values alone', () {
    const row = ReferenceRow('Dianteiro', 'Semi-convergência', false, [
      ReferenceCell([]), ReferenceCell(['+00.00°']), ReferenceCell(['+00.00°']),
      ReferenceCell([]), ReferenceCell(['00.10']),
    ]);
    const left = FrontReadTarget('Semi-convergência', 1, 50, 50, 40, 16);
    const negative = FrontReadTarget('Semi-convergência', 3, 100, 50, 40, 16);
    const positive = FrontReadTarget('Semi-convergência', 4, 150, 50, 40, 16);
    final targets = alternateFrontTargets([row], [left, positive, negative]);
    expect(targets, [negative, positive]);
    expect(alternateFrontTargets([row], [left, positive, negative], limit: 1), [negative]);
    final updated = mergeFrontReadings([row], {negative: '-00.10°', positive: '+00.10°'});
    expect(updated.single.cells[3].display, '-00.10°');
    expect(updated.single.cells[1].display, '+00.00°');
    expect(updated.single.cells[4].candidates, containsAll(['00.10', '+00.10°']));
  });

  test('alternate crops do not overwrite original-pass files', () async {
    final folder = await Directory.systemTemp.createTemp('alternate-crop-test-');
    try {
      final source = File('${folder.path}/source.png');
      await source.writeAsBytes(img.encodePng(img.Image(width: 200, height: 100)));
      const targets = [FrontReadTarget('Cambagem', 1, 50, 50, 40, 16)];
      final first = prepareFrontCrops(FrontCropRequest(source.path, folder.path, targets));
      final second = prepareFrontCrops(FrontCropRequest(source.path, folder.path, targets, alternate: true));
      expect(first.single, isNotNull);
      expect(second.single, isNotNull);
      expect(first.single, isNot(second.single));
      expect(await File(first.single!).exists(), isTrue);
      expect(await File(second.single!).exists(), isTrue);
    } finally {
      await folder.delete(recursive: true);
    }
  });
}
