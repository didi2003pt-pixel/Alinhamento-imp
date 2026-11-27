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

  test('do not hide sign conflicts or suspicious third digit', () {
    expect(const ReferenceCell(['-01.75°', '+01.75°']).conflict, isTrue);
    expect(const ReferenceCell(['+13.139', '+13.13']).conflict, isTrue);
    expect(const ReferenceCell(['00.009']).needsFormatReview, isTrue);
    expect(const ReferenceCell(['00.009']).display, '00.009');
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

  test('missing rear labels remain blank despite front geometry', () {
    final lines = sample.lines.where((b) => b.y < 600).toList();
    final rows = parseCorghiReference(lines, sample.headers.where((b) => b.y < 500).toList(),
      sample.sampleWords());
    expect(rows.where((r) => r.axle == 'Traseiro').every((r) => !r.hasCandidate), isTrue);
  });
}
