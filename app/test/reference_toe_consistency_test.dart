import 'package:alignment_center/corghi_reference.dart';
import 'package:alignment_center/reference_toe_consistency.dart';
import 'package:flutter_test/flutter_test.dart';

List<ReferenceRow> fixture(String total, String left, String right, {String axle = 'Dianteiro'}) => [
  ReferenceRow(axle, 'Convergência total', true, [
    ReferenceCell([total]), const ReferenceCell([]), const ReferenceCell([]),
    const ReferenceCell([]), const ReferenceCell([]),
  ]),
  ReferenceRow(axle, 'Semi-convergência', false, [
    const ReferenceCell([]), ReferenceCell([left]), ReferenceCell([right]),
    const ReferenceCell([]), const ReferenceCell([]),
  ]),
];

void main() {
  test('true zero and negative/positive cancellation are valid', () {
    expect(checkReferenceToe(fixture('+00.00°', '+00.00°', '+00.00°'), 'Dianteiro'),
      ToeConsistency.compatible);
    expect(checkReferenceToe(fixture('+00.00°', '-00.20°', '+00.20°'), 'Dianteiro'),
      ToeConsistency.compatible);
  });

  test('rear reference example and independent rounding', () {
    expect(checkReferenceToe(fixture('+00.32°', '+00.16°', '+00.16°', axle: 'Traseiro'), 'Traseiro'),
      ToeConsistency.compatible);
    expect(checkReferenceToe(fixture('+00.31°', '+00.16°', '+00.16°'), 'Dianteiro'),
      ToeConsistency.compatible);
  });

  test('decimal and sexagesimal notation are not silently conflated', () {
    expect(checkReferenceToe(fixture('+01.10°', '+00.40°', '+00.30°'), 'Dianteiro'),
      ToeConsistency.notationDependent);
    expect(checkReferenceToe(fixture('+00.70°', '+00.40°', '+00.30°'), 'Dianteiro'),
      ToeConsistency.compatible);
  });

  test('divergent nominal values produce a diagnostic but remain unchanged', () {
    final rows = fixture('+00.32°', '+00.16°', '+00.01°');
    expect(checkReferenceToe(rows, 'Dianteiro'), ToeConsistency.divergent);
    expect(rows[1].cells[2].display, '+00.01°');
  });

  test('missing, ambiguous or malformed values are not calculated', () {
    for (final bad in ['00.16°', '+00.16', '+00.169', '—']) {
      expect(checkReferenceToe(fixture('+00.32°', '+00.16°', bad), 'Dianteiro'),
        ToeConsistency.unavailable);
    }
    expect(checkReferenceToe(fixture('+00.32°', '+00.16°', '+00.16°'), 'Traseiro'),
      ToeConsistency.unavailable);
  });
}
