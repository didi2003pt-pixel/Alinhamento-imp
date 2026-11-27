import 'package:alignment_center/corghi_reference.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('joins explicit split minus and degree glyphs on the same OCR line', () {
    final joined = joinNumericPunctuation(const [
      OcrBox('−', 4, 20, 6, 4),
      OcrBox('01.75', 25, 20, 32, 12),
      OcrBox('°', 44, 16, 5, 5),
    ]);
    expect(joined.single.text, '-01.75°');
    expect(joined.single.y, 20);
  });

  test('does not borrow a distant sign or create a missing glyph', () {
    expect(joinNumericPunctuation(const [
      OcrBox('-', 4, 20, 6, 4),
      OcrBox('01.75', 75, 20, 32, 12),
    ]), isEmpty);
    expect(joinNumericPunctuation(const [
      OcrBox('01.75', 25, 20, 32, 12),
    ]), isEmpty);
  });

  test('does not override explicit signs or truncate invalid readings', () {
    expect(joinNumericPunctuation(const [
      OcrBox('-', 4, 20, 6, 4),
      OcrBox('+01.75°', 25, 20, 32, 12),
    ]), isEmpty);
    expect(joinNumericPunctuation(const [
      OcrBox('00.009', 25, 20, 32, 12),
      OcrBox('°', 44, 16, 5, 5),
    ]), isEmpty);
  });
}
