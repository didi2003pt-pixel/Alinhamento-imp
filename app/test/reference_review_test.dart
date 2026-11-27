import 'package:alignment_center/reference_draft_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('manual confirmation adds only the missing degree symbol', () {
    expect(confirmedReferenceNotation('+00.00'), '+00.00°');
    expect(confirmedReferenceNotation('-01.75'), '-01.75°');
    expect(confirmedReferenceNotation('−01.75°'), '-01.75°');
    expect(confirmedReferenceNotation('+00.00°'), '+00.00°');
    expect(confirmedReferenceNotation('01.00'), isNull);
    expect(confirmedReferenceNotation('+13.139'), isNull);
    expect(confirmedReferenceNotation('00.009'), isNull);
    expect(confirmedReferenceNotation(''), isNull);
    expect(confirmedReferenceNotation('+'), isNull);
  });

  test('reference review preserves explicit signs and two-place notation', () {
    for (final value in ['-01.75°', '+00.00°', '+6.20°', '-0,10°']) {
      expect(validReferenceNotation(value), isTrue);
    }
    for (final value in ['01.00', '01.00°', '+13.139°', '00.009', '', '+01.00']) {
      expect(validReferenceNotation(value), isFalse);
    }
  });
}
