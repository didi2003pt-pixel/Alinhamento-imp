import 'package:alignment_center/corghi_reference.dart';
import 'package:flutter_test/flutter_test.dart';

OcrBox b(String text, double x, double y, [double w = 40, double h = 12]) =>
    OcrBox(text, x, y, w, h);
final lines = [
  b('EIXO DIANTEIRO', 100, 100),
  b('Convergência total', 120, 140),
  b('Semi-convergência', 120, 160),
  b('Cambagem', 120, 180),
  b('Ângulo de avanço', 120, 200),
  b('EIXO TRASEIRO', 100, 300),
  b('Convergência total', 120, 340),
  b('Semi-convergência', 120, 360),
  b('Cambagem', 120, 380),
];
final headers = [
  for (final y in [100.0, 300.0]) ...[
    b('Dado', 400, y), b('Tolerância', 560, y), b('Tolerância', 700, y),
    b('ES', 357, y + 20), b('DIF', 443, y + 20),
  ],
];
void main() {
  test('preserves axle, columns, signs and missing cells', () {
    final rows = parseCorghiReference(lines, headers, [
      b('+00.00°', 400, 140), b('-00.20°', 560, 140),
      b('+00.20°', 700, 140), b('+00.01°', 357, 160),
      b('+00.02°', 443, 160), b('-01.75°', 357, 380),
      b('-01.70°', 443, 380),
    ]);
    expect(rows[0].cells[0].display, '+00.00°');
    expect(rows[0].cells[1].display, '—');
    expect(rows[0].cells[3].display, '-00.20°');
    expect(rows[1].cells[1].display, '+00.01°');
    expect(rows[1].cells[2].display, '+00.02°');
    expect(rows[2].cells[1].display, '—');
    final rearCamber = rows.singleWhere((r) => r.axle == 'Traseiro' && r.label == 'Cambagem');
    expect(rearCamber.cells[1].display, '-01.75°');
    expect(rearCamber.cells[2].display, '-01.70°');
  });
  test('disagreement between OCR passes is explicit', () {
    final rows = parseCorghiReference(lines, headers, [
      b('-00.20°', 560, 140), b('+00.20°', 560, 140),
    ]);
    expect(rows[0].cells[3].conflict, isTrue);
    expect(rows[0].cells[3].display, 'Conflito');
  });
  test('missing headers prevent positional guesses', () {
    final rows = parseCorghiReference(lines, [], [b('+00.00°', 400, 140)]);
    expect(rows.every((r) => !r.hasCandidate), isTrue);
  });
  test('unlabelled row is not populated by nearby numbers', () {
    final rows = parseCorghiReference(lines, headers, [b('+13.13°', 357, 220)]);
    final king = rows.singleWhere((r) => r.label == 'Incl. King Pin');
    expect(king.hasCandidate, isFalse);
  });
}
