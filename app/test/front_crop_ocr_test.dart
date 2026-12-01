import 'package:alignment_center/corghi_reference.dart';
import 'package:flutter_test/flutter_test.dart';
import 'corghi_sample_regression_test.dart' as fixture;

void main() {
  test('every applicable cell of a recognised row gets a bounded rectangle', () {
    final targets = <FrontReadTarget>[];
    parseCorghiReference(fixture.lines, fixture.headers, fixture.sampleWords(),
      cellTargets: targets);
    // 35 applicable front positions and 17 rear positions.
    expect(targets.where((t) => t.axle == 'Dianteiro').length, 35);
    expect(targets.where((t) => t.axle == 'Traseiro').length, 17);
    expect(targets.every((t) => t.height < 19 && t.width > 0), isTrue);
    expect(targets.map((t) => t.key).toSet().length, targets.length);
  });

  test('re-read selection: front priority first, then other front, then rear', () {
    final words = fixture.sampleWords()
      ..removeWhere((b) => b.y == 431 && b.x == 412)
      ..add(const OcrBox('06.20', 412, 431, 55, 14))
      ..removeWhere((b) => b.y == 412 && b.x == 495)
      ..removeWhere((b) => b.y == 651 && b.x == 430)
      ..removeWhere((b) => b.y == 507 && b.x == 450);
    final targets = <FrontReadTarget>[];
    final rows = parseCorghiReference(fixture.lines, fixture.headers, words,
      cellTargets: targets);
    final selected = selectRereadTargets(rows, targets);
    final keys = selected.map((t) => t.key).toList();
    expect(keys.take(2), containsAll([
      'Dianteiro|Cambagem|2', 'Dianteiro|Ângulo de avanço|1']));
    // Missing before uncertain inside the priority tier.
    expect(keys.first, 'Dianteiro|Cambagem|2');
    expect(keys.indexOf('Dianteiro|Esterçamento máx. Interno|0'),
      lessThan(keys.indexOf('Traseiro|Cambagem|1')));
    // Unmeasured empty rows are still candidates; measured empty ones are not.
    expect(keys, contains('Dianteiro|Ângulo incluso|1'));
    final ink = [for (final t in targets) t.label == 'Ângulo incluso' ? 0.0 : null];
    final measured = annotateInk(rows, targets, ink);
    expect(selectRereadTargets(measured, targets).map((t) => t.key),
      isNot(contains('Dianteiro|Ângulo incluso|1')));
    expect(selectRereadTargets(rows, targets, limit: 1), hasLength(1));
  });

  test('targeted reads merge by axle and preserve contrary values as conflicts', () {
    final rows = parseCorghiReference(fixture.lines, fixture.headers, fixture.sampleWords());
    const front = FrontReadTarget('Ângulo de avanço', 1, 412, 431, 60, 16);
    const rear = FrontReadTarget('Cambagem', 1, 430, 651, 60, 16, axle: 'Traseiro');
    final updated = mergeCellReadings(rows, {front: '-06.20°', rear: '-01.75°'},
      pass: OcrPass.blueCrop);
    final row = updated.singleWhere((r) => r.axle == 'Dianteiro' && r.label == 'Ângulo de avanço');
    expect(row.cells[1].conflict, isTrue);
    expect(row.cells[2].display, '+06.20°');
    final rearCamber = updated.singleWhere((r) => r.axle == 'Traseiro' && r.label == 'Cambagem');
    expect(rearCamber.cells[1].readings.last.pass, OcrPass.blueCrop);
    final frontCamber = updated.singleWhere((r) => r.axle == 'Dianteiro' && r.label == 'Cambagem');
    expect(frontCamber.cells[1].readings.any((r) => r.crop != null), isFalse);
  });

  test('crop candidates: one normalised token with two decimals', () {
    expect(cropCandidate('+06.20°+06.20°'), isNull);
    expect(cropCandidate('−01.75°'), '-01.75°');
    // Unsigned tokens add digit and unit evidence, never a sign.
    expect(cropCandidate('06.20'), '06.20');
    // Recorded confusions: + read as a bullet, ° read as a ring letter.
    expect(cropCandidate('•34.10°'), '34.10°');
    expect(cropCandidate('-01.00o'), '-01.00');
    // Degree glyph read as a digit is kept for corroboration, never alone.
    expect(cropCandidate('+13.139'), '+13.139');
    expect(cropCandidate('00.109'), '00.109');
    expect(cropCandidate('+13.138'), isNull);
    // Letters inside the digits are never turned into digits.
    expect(cropCandidate('U0.20'), isNull);
    expect(cropCandidate('-O0.50•'), isNull);
  });
}
