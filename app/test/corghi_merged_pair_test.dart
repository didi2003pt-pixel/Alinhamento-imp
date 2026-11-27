import 'package:alignment_center/corghi_reference.dart';
import 'package:flutter_test/flutter_test.dart';
import 'corghi_sample_regression_test.dart' as fixture;

void main() {
  test('recovers pairs observed in raw OCR without inventing degrees', () {
    for (final entry in {
      '+00.00°+00.00': ['+00.00°', '+00.00'],
      '+00.00+00.00': ['+00.00', '+00.00'],
      '+06.20°+06.20°': ['+06.20°', '+06.20°'],
      '-01.75° -01.75°': ['-01.75°', '-01.75°'],
      '+02.31° -03.42°': ['+02.31°', '-03.42°'],
    }.entries) {
      expect(splitReferencePair(OcrBox(entry.key, 453.5, 394, 138, 14), 412, 495), entry.value);
    }
  });

  test('refuses malformed, narrow, misplaced and ambiguous pairs', () {
    for (final value in ['00.109', '+00.320', '+00.00+00.009', '+00.0000.00', '+00.00+00.00+00.00']) {
      expect(splitReferencePair(OcrBox(value, 453.5, 394, 138, 14), 412, 495), isNull);
    }
    expect(splitReferencePair(const OcrBox('+00.00+00.00', 610, 394, 138, 14), 412, 495), isNull);
    expect(splitReferencePair(const OcrBox('+00.00+00.00', 453.5, 394, 40, 14), 412, 495), isNull);
  });

  test('assigns a merged row to its left and right cells, not tolerances', () {
    final words = fixture.sampleWords()..removeWhere((b) => b.y == 431 && (b.x == 412 || b.x == 495));
    words.add(const OcrBox('+06.20°+06.20°', 453.5, 431, 138, 14));
    final rows = parseCorghiReference(fixture.lines, fixture.headers, words);
    final row = rows.singleWhere((r) => r.axle == 'Dianteiro' && r.label == 'Ângulo de avanço');
    expect(row.cells[1].display, '+06.20°');
    expect(row.cells[2].display, '+06.20°');
    expect(row.cells[3].display, '-01.00°');
    expect(row.cells[4].display, '+01.00°');
  });

  test('merged pairs never override conflicting independent readings', () {
    final words = fixture.sampleWords()
      ..add(const OcrBox('+06.20°-06.20°', 453.5, 431, 138, 14));
    final rows = parseCorghiReference(fixture.lines, fixture.headers, words);
    final row = rows.singleWhere((r) => r.axle == 'Dianteiro' && r.label == 'Ângulo de avanço');
    expect(row.cells[1].conflict, isFalse);
    expect(row.cells[2].conflict, isTrue);
  });
}
