import 'package:alignment_center/reference_review.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reference review preserves explicit signs and two-place notation', () {
    for (final value in ['-01.75°', '+00.00°', '+6.20°', '-0,10°']) {
      expect(validReferenceNotation(value), isTrue);
    }
    for (final value in ['01.00', '01.00°', '+13.139°', '00.009', '', '+01.00']) {
      expect(validReferenceNotation(value), isFalse);
    }
  });
}
