import 'package:alignment_center/corghi_reference.dart';
import 'package:flutter_test/flutter_test.dart';

// Manually transcribed visible reference screen. Coordinates are illustrative
// OCR boxes derived from the photo, NOT output of the real ML Kit engine.
// No client data and no source image are stored in the repository.
class SampleRow {
  const SampleRow(this.axle, this.label, this.y, this.cells);
  final String axle;
  final String label;
  final double y;
  final List<String?> cells;
}

const sample = [
  SampleRow('Dianteiro', 'Convergência total', 374, ['+00.00°', null, null, '-00.20°', '+00.20°']),
  SampleRow('Dianteiro', 'Semi-convergência', 394, [null, '+00.00°', '+00.00°', '-00.10°', '+00.10°']),
  SampleRow('Dianteiro', 'Cambagem', 413, [null, '+00.00°', '+00.00°', '-01.00°', '+01.00°']),
  SampleRow('Dianteiro', 'Ângulo de avanço', 432, [null, '+06.20°', '+06.20°', '-01.00°', '+01.00°']),
  SampleRow('Dianteiro', 'Incl. King Pin', 452, [null, '+13.13°', '+13.13°', '-00.50°', '+00.50°']),
  SampleRow('Dianteiro', 'Ângulo incluso', 471, [null, null, null, null, null]),
  SampleRow('Dianteiro', 'Dif. ângulo de esterçamento', 490, [null, null, null, null, null]),
  SampleRow('Dianteiro', 'Esterçamento máx. Interno', 508, ['+43.10°', null, null, '+00.00°', '+00.00°']),
  SampleRow('Dianteiro', 'Esterçamento máx. Externo', 527, ['+34.10°', null, null, '+00.00°', '+00.00°']),
  SampleRow('Dianteiro', 'Desalinhamento (set-back)', 546, ['+00.00°', null, null, '-00.25°', '+00.25°']),
  SampleRow('Traseiro', 'Convergência total', 617, ['+00.32°', null, null, '-00.32°', '+00.32°']),
  SampleRow('Traseiro', 'Semi-convergência', 635, [null, '+00.16°', '+00.16°', '-00.16°', '+00.16°']),
  SampleRow('Traseiro', 'Cambagem', 652, [null, '-01.75°', '-01.75°', '-01.00°', '+01.00°']),
  SampleRow('Traseiro', 'Desalinhamento (set-back)', 671, [null, null, null, null, null]),
  SampleRow('Traseiro', 'Ângulo de impulso', 687, ['+00.00°', null, null, '-00.50°', '+00.50°']),
];

OcrBox box(String text, double x, double y, [double w = 55, double h = 14]) =>
    OcrBox(text, x, y, w, h);

final lines = [
  box('EIXO DIANTEIRO', 155, 334, 145),
  box('EIXO TRASEIRO', 180, 581, 145),
  for (final row in sample) box(row.label, 185, row.y, 150),
];

final headers = [
  box('Dado', 450, 333, 45),
  box('Tolerância', 610, 332, 95),
  box('Tolerância', 748, 332, 95),
  box('ES', 412, 354, 25), box('DIF', 495, 354, 26),
  box('Dado', 465, 580, 45),
  box('Tolerância', 616, 580, 95),
  box('Tolerância', 746, 580, 95),
  box('ES', 430, 599, 25), box('DIF', 506, 599, 26),
];

List<OcrBox> sampleWords() {
  final words = <OcrBox>[];
  for (final row in sample) {
    final xs = row.axle == 'Dianteiro'
        ? [450.0, 412.0, 495.0, 610.0, 748.0]
        : [470.0, 430.0, 506.0, 616.0, 746.0];
    for (var c = 0; c < row.cells.length; c++) {
      final value = row.cells[c];
      if (value != null) {
        words.add(box(value, xs[c], row.y - 1));
      }
    }
  }
  return words;
}

void main() {
  test('reference photo transcription: all 15 rows and 42 populated cells', () {
    final rows = parseCorghiReference(lines, headers, sampleWords());
    expect(rows.length, 15);
    var populated = 0;
    for (final expected in sample) {
      final row = rows.singleWhere((r) =>
          r.axle == expected.axle && r.label == expected.label);
      for (var c = 0; c < expected.cells.length; c++) {
        expect(row.cells[c].display, expected.cells[c] ?? '—',
          reason: '${expected.axle} / ${expected.label} / coluna $c');
        if (row.cells[c].candidates.isNotEmpty) populated++;
      }
    }
    expect(populated, 42);
  });

  test('the negative camber must not be invented if OCR misses it', () {
    final words = sampleWords()..removeWhere((b) =>
        b.text == '-01.75°' && b.x == 430);
    final rows = parseCorghiReference(lines, headers, words);
    final row = rows.singleWhere((r) => r.axle == 'Traseiro' && r.label == 'Cambagem');
    expect(row.cells[1].display, '—');
    expect(row.cells[2].display, '-01.75°');
  });

  test('a sign disagreement in the same cell is visible, not averaged', () {
    final words = sampleWords()..add(box('+01.75°', 430, 651));
    final rows = parseCorghiReference(lines, headers, words);
    final row = rows.singleWhere((r) => r.axle == 'Traseiro' && r.label == 'Cambagem');
    expect(row.cells[1].conflict, isTrue);
    expect(row.cells[1].candidates, containsAll(['-01.75°', '+01.75°']));
  });

  test('duplicate matching OCR passes do not create a false conflict', () {
    final words = sampleWords();
    final rows = parseCorghiReference(lines, headers, [...words, ...words]);
    expect(rows.expand((r) => r.cells).any((c) => c.conflict), isFalse);
  });
}
