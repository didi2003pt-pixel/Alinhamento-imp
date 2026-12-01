import 'package:alignment_center/corghi_reference.dart';
import 'package:flutter_test/flutter_test.dart';
import 'corghi_sample_regression_test.dart' as sample;

void main() {
  test('format-only variations do not create false conflicts', () {
    const zero = ReferenceCell(['+00.00°', '00.00']);
    expect(zero.conflict, isFalse);
    expect(zero.display, '+00.00°');
    expect(zero.needsSignReview, isFalse);
    const plus = ReferenceCell(['+00.20°', '+00.20']);
    expect(plus.conflict, isFalse);
    expect(plus.display, '+00.20°');
    const unsigned = ReferenceCell(['01.00']);
    expect(unsigned.needsSignReview, isTrue);
    expect(unsigned.needsUnitReview, isTrue);
    expect(unsigned.display, '01.00');
    const partial = ReferenceCell(['-01.00°', '01.00']);
    expect(partial.conflict, isFalse);
    expect(partial.display, '-01.00°');
    expect(partial.needsSignReview, isTrue);
  });

  test('do not hide sign conflicts or an uncorroborated third digit', () {
    expect(const ReferenceCell(['-01.75°', '+01.75°']).conflict, isTrue);
    expect(const ReferenceCell(['00.009']).needsFormatReview, isTrue);
    expect(const ReferenceCell(['00.009']).display, '00.009');
    // A third digit other than the observed degree confusions stays numeric.
    expect(const ReferenceCell(['+13.138', '+13.13']).conflict, isTrue);
    // Different digits remain a real divergence.
    expect(const ReferenceCell(['+13.139', '+13.14°']).conflict, isTrue);
  });

  test('degree glyph read as 9/0 is typographic when digits are corroborated', () {
    // Observed on device: +13.139 / +13.13, 00.109, 00.009, +00.320.
    const kingPin = ReferenceCell(['+13.139', '+13.13°']);
    expect(kingPin.conflict, isFalse);
    expect(kingPin.needsFormatReview, isFalse);
    expect(kingPin.display, '+13.13°');
    const tolerance = ReferenceCell(['+00.320', '+00.32']);
    expect(tolerance.conflict, isFalse);
    expect(tolerance.display, '+00.32');
    // Corroboration never supplies the unit.
    expect(tolerance.needsUnitReview, isTrue);
    const zero = ReferenceCell(['00.009', '+00.00°']);
    expect(zero.conflict, isFalse);
    expect(zero.needsSignReview, isFalse);
    expect(zero.display, '+00.00°');
    // The typographic variant still carries its own sign evidence.
    expect(const ReferenceCell(['-13.139', '+13.13°']).conflict, isTrue);
  });

  test('rear missing headers uses bounded front geometry only with rear labels', () {
    final diagnostics = <String, String>{};
    final headers = sample.headers.where((b) => b.y < 500).toList();
    final rows = parseCorghiReference(sample.lines, headers, sample.sampleWords(),
      diagnostics: diagnostics);
    final rear = rows.singleWhere((r) => r.axle == 'Traseiro' && r.label == 'Cambagem');
    expect(rear.cells[1].display, '-01.75°');
    expect(rear.cells[2].display, '-01.75°');
    expect(diagnostics['Traseiro'], contains('estimadas'));
  });

  test('estimated rear columns need their own header or numeric evidence', () {
    final headers = sample.headers.where((b) => b.y < 500).toList();
    // Numbers of at least two rear rows confirm each estimated column.
    final targets = <FrontReadTarget>[];
    final diagnostics = <String, String>{};
    parseCorghiReference(sample.lines, headers, sample.sampleWords(),
      cellTargets: targets, diagnostics: diagnostics);
    expect(targets.where((t) => t.axle == 'Dianteiro'), hasLength(35));
    expect(targets.where((t) => t.axle == 'Traseiro'), hasLength(17));
    expect(diagnostics['Traseiro'], contains('5/5 confirmadas'));
    // Without rear tolerance + values that column stays an estimate: it is
    // still used to place readings but never measured or re-read.
    final words = sample.sampleWords()..removeWhere((b) => b.y > 600 && b.x == 746);
    final partial = <FrontReadTarget>[];
    parseCorghiReference(sample.lines, headers, words, cellTargets: partial);
    final rear = partial.where((t) => t.axle == 'Traseiro');
    expect(rear.where((t) => t.column == 4), isEmpty);
    expect(rear.where((t) => t.column == 3), hasLength(5));
  });

  test('deformed OCR labels still match one row: accents and stray marks', () {
    final lines = [
      for (final b in sample.lines)
        if (b.text == 'Ângulo de impulso') OcrBox('|Āngulo de impulso', b.x, b.y, b.width, b.height)
        else if (b.text == 'Dif. ângulo de esterçamento') OcrBox('Dif. ångulo de esterçamento', b.x, b.y, b.width, b.height)
        else b,
    ];
    final targets = <FrontReadTarget>[];
    final rows = parseCorghiReference(lines, sample.headers, sample.sampleWords(),
      cellTargets: targets);
    final impulse = rows.singleWhere((r) => r.axle == 'Traseiro' && r.label == 'Ângulo de impulso');
    expect(impulse.cells[0].display, '+00.00°');
    expect(impulse.cells[3].display, '-00.50°');
    expect(targets.where((t) => t.label == 'Dif. ângulo de esterçamento'), hasLength(3));
  });

  test('missing rear labels remain blank despite front geometry', () {
    final lines = sample.lines.where((b) => b.y < 600).toList();
    final rows = parseCorghiReference(lines, sample.headers.where((b) => b.y < 500).toList(),
      sample.sampleWords());
    expect(rows.where((r) => r.axle == 'Traseiro').every((r) => !r.hasCandidate), isTrue);
  });
}
