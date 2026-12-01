import 'dart:io';
import 'package:alignment_center/corghi_reference.dart';
import 'package:alignment_center/ocr_preprocess.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  test('second re-read targets missing cells first and leaves clear values alone', () {
    const row = ReferenceRow('Dianteiro', 'Semi-convergência', false, [
      ReferenceCell([]), ReferenceCell(['+00.00°']), ReferenceCell(['+00.00°']),
      ReferenceCell([]), ReferenceCell(['00.10']),
    ]);
    const left = FrontReadTarget('Semi-convergência', 1, 50, 50, 40, 16);
    const negative = FrontReadTarget('Semi-convergência', 3, 100, 50, 40, 16);
    const positive = FrontReadTarget('Semi-convergência', 4, 150, 50, 40, 16);
    final targets = remainingRereadTargets([row], [left, positive, negative]);
    expect(targets, [negative, positive]);
    expect(remainingRereadTargets([row], [left, positive, negative], limit: 1), [negative]);
    final updated = mergeCellReadings([row], {negative: '-00.10°', positive: '+00.10°'});
    expect(updated.single.cells[3].display, '-00.10°');
    expect(updated.single.cells[1].display, '+00.00°');
    expect(updated.single.cells[4].candidates, containsAll(['00.10', '+00.10°']));
  });

  test('a cell measured empty is never re-read', () {
    const row = ReferenceRow('Dianteiro', 'Ângulo incluso', false, [
      ReferenceCell([]), ReferenceCell([], ink: 0), ReferenceCell([], ink: .25),
      ReferenceCell([]), ReferenceCell([]),
    ]);
    const empty = FrontReadTarget('Ângulo incluso', 1, 50, 50, 40, 16);
    const unread = FrontReadTarget('Ângulo incluso', 2, 100, 50, 40, 16);
    expect(remainingRereadTargets([row], [empty, unread]), [unread]);
    expect(selectRereadTargets([row], [empty, unread]), [unread]);
  });

  test('cell crops: one decode, both variants, bounded, source untouched', () async {
    final folder = await Directory.systemTemp.createTemp('cell-crop-test-');
    try {
      final source = File('${folder.path}/source.png');
      final bytes = img.encodePng(img.Image(width: 200, height: 100));
      await source.writeAsBytes(bytes);
      const targets = [
        FrontReadTarget('Cambagem', 1, 50, 50, 40, 16),
        FrontReadTarget('Cambagem', 2, 1, 50, 40, 16),
      ];
      const row = ReferenceRow('Dianteiro', 'Cambagem', false, [
        ReferenceCell([]), ReferenceCell([]), ReferenceCell([]),
        ReferenceCell(['-01.00°']), ReferenceCell(['+01.00°']),
      ]);
      final result = prepareCellCrops(CellCropRequest(prepared: source.path,
        destination: folder.path, targets: targets, rows: const [row]));
      expect(result.native, isFalse);
      expect(result.ink[0], 0);
      expect(result.ink[1], isNull, reason: 'outside the image');
      // Measured empty: no crop is written for it.
      expect(result.blue, isEmpty);
      final unmeasured = prepareCellCrops(CellCropRequest(prepared: source.path,
        destination: folder.path, targets: targets,
        rows: const [row], limit: 0));
      expect(unmeasured.colour, isEmpty);
      expect(await source.readAsBytes(), bytes);
    } finally {
      await folder.delete(recursive: true);
    }
  });
}
