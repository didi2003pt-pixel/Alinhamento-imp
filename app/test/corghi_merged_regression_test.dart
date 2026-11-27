import 'package:alignment_center/corghi_reference.dart';
import 'package:flutter_test/flutter_test.dart';
import 'corghi_sample_regression_test.dart' as fixture;

void main() {
  test('recovers all joined left/right pairs without changing other cells', () {
    final words = fixture.sampleWords();
    for (final row in fixture.sample.where((r) =>
        r.cells[1] != null && r.cells[2] != null)) {
      final front = row.axle == 'Dianteiro';
      final left = front ? 412.0 : 430.0;
      final right = front ? 495.0 : 506.0;
      words.removeWhere((b) => b.y == row.y - 1 && (b.x == left || b.x == right));
      words.add(OcrBox(row.cells[1]! + row.cells[2]!,
        (left + right) / 2, row.y - 1, right - left + 55, 14));
    }
    final actual = parseCorghiReference(fixture.lines, fixture.headers, words);
    for (final expected in fixture.sample) {
      final row = actual.singleWhere((r) =>
        r.axle == expected.axle && r.label == expected.label);
      for (var c = 0; c < 5; c++) {
        expect(row.cells[c].display, expected.cells[c] ?? '—',
          reason: '${row.axle} ${row.label} column $c');
      }
    }
  });

  test('asymmetric merged pair retains left/right order and does not leak to adjacent row', () {
    final words = fixture.sampleWords()
      ..removeWhere((b) => b.y == 431 && (b.x == 412 || b.x == 495))
      ..add(const OcrBox('+02.31°-03.42°', 453.5, 431, 138, 14));
    final actual = parseCorghiReference(fixture.lines, fixture.headers, words);
    final advance = actual.singleWhere((r) => r.axle == 'Dianteiro' && r.label == 'Ângulo de avanço');
    final camber = actual.singleWhere((r) => r.axle == 'Dianteiro' && r.label == 'Cambagem');
    final kingpin = actual.singleWhere((r) => r.axle == 'Dianteiro' && r.label == 'Incl. King Pin');
    expect(advance.cells[1].display, '+02.31°');
    expect(advance.cells[2].display, '-03.42°');
    expect(camber.cells[1].display, '+00.00°');
    expect(camber.cells[2].display, '+00.00°');
    expect(kingpin.cells[1].display, '+13.13°');
    expect(kingpin.cells[2].display, '+13.13°');
  });

  test('merged pair cannot fill a global row or an empty row without a matching y coordinate', () {
    final words = fixture.sampleWords()
      ..add(const OcrBox('+02.31°-03.42°', 453.5, 373, 138, 14))
      ..add(const OcrBox('+02.31°-03.42°', 453.5, 461, 138, 14));
    final actual = parseCorghiReference(fixture.lines, fixture.headers, words);
    final total = actual.singleWhere((r) => r.axle == 'Dianteiro' && r.label == 'Convergência total');
    final included = actual.singleWhere((r) => r.axle == 'Dianteiro' && r.label == 'Ângulo incluso');
    expect(total.cells[0].display, '+00.00°');
    expect(total.cells[1].candidates, isEmpty);
    expect(total.cells[2].candidates, isEmpty);
    expect(included.hasCandidate, isFalse);
  });
}
