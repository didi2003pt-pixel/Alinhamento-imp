import 'dart:io';
import 'package:alignment_center/corghi_reference.dart';
import 'package:alignment_center/ocr_preprocess.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'corghi_sample_regression_test.dart' as fixture;

void main() {
  test('only uncertain or absent priority front cells are targeted', () {
    final words = fixture.sampleWords()
      ..removeWhere((b) => b.y == 431 && b.x == 412)
      ..add(const OcrBox('06.20', 412, 431, 55, 14))
      ..removeWhere((b) => b.y == 412 && b.x == 495)
      ..removeWhere((b) => b.y == 651 && b.x == 430);
    final targets = <FrontReadTarget>[];
    final rows = parseCorghiReference(fixture.lines, fixture.headers, words,
      frontTargets: targets);
    expect(targets.any((t) => t.label == 'Ângulo de avanço' && t.column == 1), isTrue);
    expect(targets.any((t) => t.label == 'Cambagem' && t.column == 2), isTrue);
    expect(targets.every((t) => frontPriorityLabels.contains(t.label)), isTrue);
    expect(targets.every((t) => t.height < 19 && t.width > 0), isTrue);
    final target = targets.firstWhere((t) => t.label == 'Ângulo de avanço' && t.column == 1);
    final updated = mergeFrontReadings(rows, {target: '+06.20°'});
    final row = updated.singleWhere((r) => r.axle == 'Dianteiro' && r.label == 'Ângulo de avanço');
    expect(row.cells[1].candidates, containsAll(['06.20', '+06.20°']));
    final rear = updated.singleWhere((r) => r.axle == 'Traseiro' && r.label == 'Cambagem');
    expect(rear.cells[1].candidates, isEmpty);
  });

  test('targeted pass preserves contrary values as conflicts', () {
    final rows = parseCorghiReference(fixture.lines, fixture.headers, fixture.sampleWords());
    const target = FrontReadTarget('Ângulo de avanço', 1, 412, 431, 60, 16);
    final updated = mergeFrontReadings(rows, {target: '-06.20°'});
    final row = updated.singleWhere((r) => r.axle == 'Dianteiro' && r.label == 'Ângulo de avanço');
    expect(row.cells[1].conflict, isTrue);
    expect(row.cells[2].display, '+06.20°');
    expect(frontCropCandidate('00.109'), isNull);
    expect(frontCropCandidate('+06.20°+06.20°'), isNull);
    expect(frontCropCandidate('06.20'), isNull);
    expect(frontCropCandidate('−01.75°'), '-01.75°');
  });

  test('crop stays within the image and is enlarged without touching the source', () async {
    final folder = await Directory.systemTemp.createTemp('front-crop-test-');
    try {
      final source = File('${folder.path}/source.png');
      final bytes = img.encodePng(img.Image(width: 200, height: 100));
      await source.writeAsBytes(bytes);
      final output = prepareFrontCrops(FrontCropRequest(source.path, folder.path, const [
        FrontReadTarget('Cambagem', 1, 50, 50, 40, 16),
        FrontReadTarget('Cambagem', 2, 1, 50, 40, 16),
      ]));
      expect(output[0], isNotNull);
      expect(output[1], isNull);
      final decoded = img.decodeImage(await File(output[0]!).readAsBytes())!;
      expect(decoded.width, 120);
      expect(decoded.height, 48);
      expect(await source.readAsBytes(), bytes);
    } finally {
      await folder.delete(recursive: true);
    }
  });
}
