import 'package:alignment_center/corghi_reference.dart';
import 'package:alignment_center/reference_pdf.dart';
import 'package:alignment_center/reference_read_counts.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/pdf_content.dart';
import 'support/reference_scoring.dart';

ReferenceCell cell(List<(OcrPass?, String)> reads, {double? ink}) => ReferenceCell(
  {for (final r in reads) r.$2}.toList(),
  readings: [for (final r in reads) ReferenceReading(r.$2, pass: r.$1)],
  ink: ink,
);

void main() {
  group('sign corroboration', () {
    test('an explicit plus certifies itself: its vertical stroke was seen', () {
      final c = cell([(OcrPass.original, '+06.20°'), (OcrPass.blue, '06.20°')]);
      expect(c.needsSignReview, isFalse);
      expect(c.display, '+06.20°');
    });

    test('a minus next to an unsigned reading needs a second pass', () {
      final c = cell([(OcrPass.original, '-01.75°'), (OcrPass.blue, '01.75')]);
      expect(c.needsSignReview, isTrue);
      expect(c.display, '-01.75°');
    });

    test('two distinct passes with the same minus confirm it', () {
      final c = cell([
        (OcrPass.original, '-01.75°'), (OcrPass.blue, '01.75°'),
        (OcrPass.blueCrop, '-01.75°'),
      ]);
      expect(c.signSupport('-'), 2);
      expect(c.needsSignReview, isFalse);
      expect(c.needsReview(1), isFalse);
    });

    test('display assembles components read in the cell, never elsewhere', () {
      final c = cell([(OcrPass.original, '+00.10'), (OcrPass.blueCrop, '00.10°')]);
      expect(c.display, '+00.10°');
      expect(c.notationIncomplete, isFalse);
      final unsigned = cell([(OcrPass.blue, '00.00°')]);
      expect(unsigned.display, '00.00°');
      expect(unsigned.notationIncomplete, isTrue);
      expect(unsigned.needsReview(3), isFalse);
    });

    test('the degree-as-digit variant needs a different pass to corroborate', () {
      final same = cell([(OcrPass.original, '+43.109'), (OcrPass.original, '+43.10')]);
      expect(same.needsFormatReview, isTrue);
      final other = cell([(OcrPass.originalCrop, '+00.009'), (OcrPass.blueCrop, '00.00°')]);
      expect(other.needsFormatReview, isFalse);
      expect(other.display, '+00.00°');
    });

    test('the same pass twice is one source, not two', () {
      final c = cell([
        (OcrPass.original, '-01.00°'), (OcrPass.original, '-01.00'),
        (OcrPass.blue, '01.00°'),
      ]);
      expect(c.signSupport('-'), 1);
      expect(c.needsSignReview, isTrue);
    });

    test('opposite explicit signs remain a conflict whatever the support', () {
      final c = cell([
        (OcrPass.original, '-00.20°'), (OcrPass.blue, '-00.20°'),
        (OcrPass.blueCrop, '+00.20°'),
      ]);
      expect(c.conflict, isTrue);
      expect(c.display, 'Conflito');
    });

    test('readings without provenance never count as corroboration', () {
      expect(const ReferenceCell(['-01.00°', '01.00']).needsSignReview, isTrue);
    });
  });

  group('ink evidence', () {
    test('no candidates and no ink is empty at source, not a read failure', () {
      const empty = ReferenceCell([], ink: 0);
      expect(empty.emptyAtSource, isTrue);
      expect(const ReferenceCell([], ink: .2).emptyAtSource, isFalse);
      expect(const ReferenceCell([]).emptyAtSource, isFalse);
    });

    test('ambiguous ink or strong reflection is undetermined, never empty', () {
      expect(const ReferenceCell([], ink: .02).inkEvidence, InkEvidence.undetermined);
      expect(const ReferenceCell([], ink: 0, glare: .6).inkEvidence,
        InkEvidence.undetermined);
      expect(const ReferenceCell([], ink: 0, glare: .6).emptyAtSource, isFalse);
      expect(const ReferenceCell([], ink: 0, glare: .1).emptyAtSource, isTrue);
    });

    test('screen unit completes notation only for well-formed agreed values', () {
      const cell = ReferenceCell(['+00.25'], screenUnit: '°');
      expect(cell.display, '+00.25°');
      expect(cell.unitFromScreen, isTrue);
      expect(cell.needsUnitReview, isFalse);
      expect(const ReferenceCell(['00.009'], screenUnit: '°').unitFromScreen, isFalse);
    });

    test('a value in a cell without visible text is an association doubt', () {
      const misplaced = ReferenceCell(['+00.00°'], ink: 0);
      expect(misplaced.inkContradiction, isTrue);
      expect(misplaced.needsReview(0), isTrue);
      expect(const ReferenceCell(['+00.00°'], ink: .3).needsReview(0), isFalse);
    });

    test('scoring: zero is numerically equal whatever its sign, fidelity apart', () {
      const rows = [ReferenceRow('Dianteiro', 'Cambagem', false, [
        ReferenceCell([]), ReferenceCell(['-00.00°']), ReferenceCell(['+01.00°']),
        ReferenceCell(['01.00°']), ReferenceCell(['00.00°']),
      ])];
      final score = scoreReference(rows, const [
        TruthCell('Dianteiro', 'Cambagem', 1, '+00.00°'),
        TruthCell('Dianteiro', 'Cambagem', 2, '-01.00°'),
        TruthCell('Dianteiro', 'Cambagem', 3, '-01.00°'),
        TruthCell('Dianteiro', 'Cambagem', 4, '+00.00°'),
      ]);
      // Zero: numerically right, sign fidelity counted separately.
      expect(score.numericOnly, 2);
      expect(score.zeroSignOpposite, 1);
      expect(score.zeroSignOmitted, 1);
      // Non-zero: never equivalent; an opposite sign without warning is silent.
      expect(score.wrongSign, 2);
      expect(score.signOmitted, 1);
      expect(score.signOpposite, 1);
      expect(score.silentErrors, 1);
      expect(score.signExact, 0);
    });

    test('counts and PDF separate empty, unread and misplaced cells', () async {
      const row = ReferenceRow('Dianteiro', 'Semi-convergência', false, [
        ReferenceCell([]),
        ReferenceCell(['+00.10°'], ink: .3),
        ReferenceCell([], ink: .28),
        ReferenceCell([], ink: 0),
        ReferenceCell(['+00.10°'], ink: 0),
      ]);
      final counts = ReferenceReadCounts.fromRows([row]);
      expect(counts.clear, 1);
      expect(counts.unread, 1);
      expect(counts.empty, 1);
      expect(counts.uncertain, 1);
      expect(counts.applicable, 3);
      expect(counts.missing, 2);
      final pdf = await ReferencePdf.preview(
        rows: [row], reviewed: const {}, date: DateTime(2026, 12, 1));
      expect(pdfPageText(pdf).single,
        contains('Semi-convergência +00.10° Por verificar * - Por verificar *'));
    });
  });
}
