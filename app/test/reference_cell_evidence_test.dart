import 'package:alignment_center/corghi_reference.dart';
import 'package:alignment_center/reference_pdf.dart';
import 'package:alignment_center/reference_read_counts.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/pdf_content.dart';

ReferenceCell cell(List<(OcrPass?, String)> reads, {double? ink}) => ReferenceCell(
  {for (final r in reads) r.$2}.toList(),
  readings: [for (final r in reads) ReferenceReading(r.$2, pass: r.$1)],
  ink: ink,
);

void main() {
  group('sign corroboration', () {
    test('one pass with the sign and one without stays under review', () {
      final c = cell([(OcrPass.original, '+06.20°'), (OcrPass.blue, '06.20°')]);
      expect(c.needsSignReview, isTrue);
      expect(c.display, '+06.20°');
    });

    test('two independent passes with the same sign confirm it', () {
      final c = cell([
        (OcrPass.original, '+06.20°'), (OcrPass.blue, '06.20°'),
        (OcrPass.blueCrop, '+06.20°'),
      ]);
      expect(c.signSupport('+'), 2);
      expect(c.needsSignReview, isFalse);
      expect(c.needsReview(1), isFalse);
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

    test('a value in a cell without visible text is an association doubt', () {
      const misplaced = ReferenceCell(['+00.00°'], ink: 0);
      expect(misplaced.inkContradiction, isTrue);
      expect(misplaced.needsReview(0), isTrue);
      expect(const ReferenceCell(['+00.00°'], ink: .3).needsReview(0), isFalse);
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
        contains('Semi-convergência ESQ. +00.10° DIR. Não lido - Posição *'));
    });
  });
}
