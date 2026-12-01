import 'package:alignment_center/corghi_reference.dart';
import 'package:flutter_test/flutter_test.dart';

import 'corghi_reference_test.dart' as fixture;

void main() {
  test('a number spanning both wheel columns is not assigned to a wheel', () {
    final rows = parseCorghiReference(fixture.lines, fixture.headers, const [
      OcrBox('+00.35°', 357, 160, 40, 12, pass: OcrPass.original),
      OcrBox('-00.47°', 443, 160, 40, 12, pass: OcrPass.original),
      OcrBox('-00.47°', 357, 160, 178, 12, pass: OcrPass.blue),
      OcrBox('-01.45°', 357, 380, 40, 12, pass: OcrPass.original),
      OcrBox('+00.63°', 443, 380, 40, 12, pass: OcrPass.original),
      OcrBox('+00.63°', 357, 380, 178, 12, pass: OcrPass.blue),
    ]);

    final front = rows[1];
    expect(front.cells[1].candidates, ['+00.35°']);
    expect(front.cells[2].candidates, ['-00.47°']);
    final rear = rows.singleWhere(
      (row) => row.axle == 'Traseiro' && row.label == 'Cambagem',
    );
    expect(rear.cells[1].candidates, ['-01.45°']);
    expect(rear.cells[2].candidates, ['+00.63°']);
  });

  test('an equidistant token cannot fill two close tolerance columns', () {
    final headers = [
      for (final box in fixture.headers)
        if (box.x == 700 && box.y == 100)
          const OcrBox('Tolerância', 645, 100, 40, 12)
        else
          box,
    ];
    final rows = parseCorghiReference(fixture.lines, headers, const [
      OcrBox('+00.00°', 400, 140, 40, 12),
      OcrBox('-00.27°', 560, 140, 40, 12),
      OcrBox('+00.63°', 602.5, 140, 40, 12),
    ]);

    expect(rows[0].cells[0].candidates, ['+00.00°']);
    expect(rows[0].cells[3].candidates, ['-00.27°']);
    expect(rows[0].cells[4].candidates, isEmpty);
  });

  test('an ambiguous or over-tall box cannot populate a neighbouring row', () {
    final lines = [
      for (final box in fixture.lines)
        if (box.y == 160) const OcrBox('Semi-convergência', 120, 157, 40, 12)
        else box,
    ];
    final rows = parseCorghiReference(lines, fixture.headers, const [
      OcrBox('-00.24°', 560, 140, 40, 12),
      OcrBox('-06.98°', 560, 148.5, 40, 6),
      OcrBox('-01.25°', 560, 157, 40, 36),
    ]);

    expect(rows[0].cells[3].candidates, ['-00.24°']);
    expect(rows[1].cells[3].candidates, isEmpty);
  });

  test('joining observed glyphs supersedes only their own fragment', () {
    const number = OcrBox('01.75', 357, 180, 32, 12, pass: OcrPass.original);
    final elements = [
      const OcrBox('−', 335, 180, 6, 4, pass: OcrPass.original),
      number,
      const OcrBox('°', 376, 176, 5, 5, pass: OcrPass.original),
    ];
    final joined = joinNumericPunctuation(elements);
    final boxes = [...elements, ...joined];
    ReferenceCell camber(List<OcrBox> readings) =>
        parseCorghiReference(fixture.lines, fixture.headers, readings)[2].cells[1];

    final reconstructed = camber(boxes);
    expect(reconstructed.display, '-01.75°');
    expect(reconstructed.needsReview(1), isFalse);
    expect(reconstructed.readings.map((reading) => reading.box),
      containsAll([number, joined.single]));
    expect(joined.single.joinedFrom, same(number));

    final independent = camber([
      ...boxes,
      const OcrBox('01.75', 357, 180, 32, 12, pass: OcrPass.blue),
    ]);
    expect(independent.needsSignReview, isTrue);
    expect(independent.conflict, isFalse);
    expect(independent.readings.map((reading) => reading.pass),
      containsAll([OcrPass.original, OcrPass.blue]));
  });

  test('an independently opposed sign remains a conflict with crop provenance', () {
    final rows = parseCorghiReference(fixture.lines, fixture.headers, const [
      OcrBox('-02.59°', 357, 180, 40, 12, pass: OcrPass.original),
    ]);
    const crop = FrontReadTarget('Cambagem', 1, 357, 180, 60, 16);
    final merged = mergeCellReadings(
      rows, {crop: '+02.59°'}, pass: OcrPass.originalCrop,
    );
    final cell = merged[2].cells[1];

    expect(cell.conflict, isTrue);
    expect(cell.candidates, ['-02.59°', '+02.59°']);
    expect(cell.readings.last.crop, same(crop));
    expect(cell.readings.last.pass, OcrPass.originalCrop);
    expect(merged[2].cells[2].candidates, isEmpty);
  });

  test('an explicit tolerance zero keeps its sign and needs no crop', () {
    final targets = <FrontReadTarget>[];
    final rows = parseCorghiReference(fixture.lines, fixture.headers, const [
      OcrBox('+00.00°', 560, 140, 40, 12),
      OcrBox('-00.00°', 700, 140, 40, 12),
    ], cellTargets: targets);

    expect(rows[0].cells[3].display, '+00.00°');
    expect(rows[0].cells[4].display, '-00.00°');
    expect(selectRereadTargets(rows, targets)
      .where((target) => target.axle == 'Dianteiro' && target.label == 'Convergência total')
      .map((target) => target.column), [0]);
  });
}
