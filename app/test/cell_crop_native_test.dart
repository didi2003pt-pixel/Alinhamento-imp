import 'dart:io';
import 'package:alignment_center/corghi_reference.dart';
import 'package:alignment_center/ocr_preprocess.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  test('crops and ink use native pixels at the prepared geometry', () async {
    final folder = await Directory.systemTemp.createTemp('native-crop-test-');
    try {
      // Native photograph 1000x600; prepared image would be 600x360.
      final native = img.Image(width: 1000, height: 600, numChannels: 3);
      img.fill(native, color: img.ColorRgb8(190, 196, 188));
      // Blue "text" inside the left cell only (native coordinates).
      img.fillRect(native, x1: 180, y1: 290, x2: 300, y2: 315,
        color: img.ColorRgb8(40, 60, 220));
      final photo = File('${folder.path}/photo.png')
        ..writeAsBytesSync(img.encodePng(native));
      final prepared = File('${folder.path}/prepared.png')
        ..writeAsBytesSync(img.encodePng(img.Image(width: 600, height: 360)));
      // Prepared coordinates = native * 0.6.
      const filled = FrontReadTarget('Cambagem', 1, 144, 181, 96, 24);
      const empty = FrontReadTarget('Cambagem', 2, 264, 181, 96, 24);
      const row = ReferenceRow('Dianteiro', 'Cambagem', false, [
        ReferenceCell([]), ReferenceCell([]), ReferenceCell([]),
        ReferenceCell(['-01.00°']), ReferenceCell(['+01.00°']),
      ]);
      final result = prepareCellCrops(CellCropRequest(prepared: prepared.path,
        native: photo.path, scale: .6, destination: folder.path,
        targets: const [filled, empty], rows: const [row]));
      expect(result.native, isTrue);
      expect(result.ink[0], greaterThan(ReferenceCell.inkThreshold));
      expect(result.ink[1], 0);
      // Only the cell with visible text is re-read.
      expect(result.blue.keys, [0]);
      expect(result.colour.keys, [0]);
      final crop = img.decodePng(File(result.blue[0]!).readAsBytesSync())!;
      final margin = (24 * 3 * .3).round();
      expect(crop.width, 96 * 3 + margin * 2);
      expect(crop.height, 24 * 3 + margin * 2);
      // The black prepared image was not used: native blue text is present.
      final darkest = crop.map((p) => p.r.toInt()).reduce((a, b) => a < b ? a : b);
      expect(darkest, lessThan(40));
    } finally {
      await folder.delete(recursive: true);
    }
  });

  test('an undecodable original falls back to the prepared image', () async {
    final folder = await Directory.systemTemp.createTemp('native-fallback-test-');
    try {
      final broken = File('${folder.path}/photo.jpg')..writeAsStringSync('not an image');
      final prepared = File('${folder.path}/prepared.png')
        ..writeAsBytesSync(img.encodePng(img.Image(width: 200, height: 100)));
      final result = prepareCellCrops(CellCropRequest(prepared: prepared.path,
        native: broken.path, scale: .6, destination: folder.path,
        targets: const [FrontReadTarget('Cambagem', 1, 50, 50, 40, 16)], rows: const []));
      expect(result.native, isFalse);
      expect(result.ink.single, 0);
    } finally {
      await folder.delete(recursive: true);
    }
  });

  test('half-maximum contrast keeps a narrow gap that fixed gain closes', () {
    // Two strokes (dominance 140) separated by a 3 px gap whose blur
    // reaches dominance 30, with 40 at the stroke edges: the geometry of a
    // small "+" next to a digit in the photographed screen.
    final crop = img.Image(width: 40, height: 10, numChannels: 3);
    img.fill(crop, color: img.ColorRgb8(200, 200, 200));
    void column(int x, int r, int b) {
      for (var y = 0; y < 10; y++) {
        crop.setPixelRgb(x, y, r, r, b);
      }
    }
    for (var x = 10; x < 16; x++) {
      column(x, 60, 200);
    }
    column(16, 150, 190);
    column(17, 160, 190);
    column(18, 150, 190);
    for (var x = 19; x < 25; x++) {
      column(x, 60, 200);
    }
    final gap = crop.getPixel(17, 5);
    expect(blueDominance(gap), 30);
    expect(fixedGainGrey(blueDominance(gap)), lessThan(160));
    expect(fixedGainGrey(blueDominance(crop.getPixel(16, 5))), lessThan(100));
    final adaptive = adaptiveBlueContrast(crop);
    expect(adaptive.getPixel(17, 5).r, 255);
    expect(adaptive.getPixel(16, 5).r, greaterThan(200));
    expect(adaptive.getPixel(12, 5).r, 0);
  });

  test('a crop without blue text is not amplified into noise', () {
    final crop = img.Image(width: 20, height: 10, numChannels: 3);
    img.fill(crop, color: img.ColorRgb8(180, 190, 185));
    crop.setPixelRgb(3, 3, 175, 180, 192);
    final out = adaptiveBlueContrast(crop);
    expect(out.every((p) => p.r == 255), isTrue);
  });
}
