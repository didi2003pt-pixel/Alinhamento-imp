import 'package:alignment_center/corghi_reference.dart';
import 'package:alignment_center/reference_draft_store.dart';
import 'package:alignment_center/reference_pdf.dart';
import 'package:alignment_center/vehicle_identity.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/pdf_content.dart';

void main() {
  const row = ReferenceRow('Traseiro', 'Cambagem', false, [
    ReferenceCell(['+91.01°']), ReferenceCell(['-01.75°']), ReferenceCell(['+09.99°']),
    ReferenceCell(['01.00']), ReferenceCell(['+01.00°', '-01.00°']),
  ]);
  const empty = ReferenceRow('Traseiro', 'Ângulo de impulso', true, [
    ReferenceCell([]), ReferenceCell([]), ReferenceCell([]),
    ReferenceCell([]), ReferenceCell([]),
  ]);
  final left = ReferenceDraftStore.key(row, 1);
  final right = ReferenceDraftStore.key(row, 2);

  test('automatic PDF needs no manual edits and labels uncertain cells', () async {
    expect(ReferencePdf.canPreview([row], {}), isTrue);
    final bytes = await ReferencePdf.preview(rows: [row, empty], reviewed: {},
      date: DateTime(2026, 11, 27));
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    final text = pdfPageText(bytes).single;
    expect(text, contains('DOCUMENTO DE TESTE - NÃO ENTREGAR AO CLIENTE'));
    expect(text, contains('Cambagem ESQ. -01.75° DIR. +09.99° 01.00 * Conflito *'));
    expect(text, contains('Ângulo de impulso Não lido Não lido Não lido'));
    expect(text, isNot(contains('N/A')));
    expect(text, isNot(contains('+91.01°')));
  });

  test('malformed OCR and opposite tolerance signs are not presented as numeric values', () async {
    const bad = ReferenceRow('Dianteiro', 'Cambagem', false, [
      ReferenceCell([]), ReferenceCell(['00.009']), ReferenceCell(['+00.00°']),
      ReferenceCell(['+01.00°']), ReferenceCell(['-01.00°']),
    ]);
    const zero = ReferenceRow('Dianteiro', 'Esterçamento', true, [
      ReferenceCell(['+43.10°']), ReferenceCell(['-92.00°']), ReferenceCell(['-92.01°']),
      ReferenceCell(['+00.00°']), ReferenceCell(['+00.00°']),
    ]);
    final bytes = await ReferencePdf.preview(
      rows: [bad, zero], reviewed: {}, date: DateTime(2026, 11, 27));
    final text = pdfPageText(bytes).single;
    expect(text, contains('Cambagem ESQ. Formato * DIR. +00.00° Sinal * Sinal *'));
    expect(text, contains('Esterçamento +43.10° +00.00° +00.00°'));
    expect(text, isNot(contains('92.0')));
    expect(text, isNot(contains('00.009')));
  });

  test('optional edits override candidates, including explicit absence', () async {
    final reviewed = <String, String?>{left: '-01.70°', right: null};
    final bytes = await ReferencePdf.preview(
      rows: [row], reviewed: reviewed, date: DateTime(2026, 11, 27));
    final text = pdfPageText(bytes).single;
    expect(text, contains('ESQ. -01.70° DIR. Ausente'));
    expect(text, isNot(contains('+09.99°')));
  });

  test('the complete reference catalogue fits one page without structural cells', () async {
    final rows = [
      for (final row in parseCorghiReference([], [], []))
        ReferenceRow(row.axle, row.label, row.global, [
          if (row.global) const ReferenceCell(['+02.37°']) else const ReferenceCell([]),
          if (row.global) const ReferenceCell([]) else const ReferenceCell(['-01.02°']),
          if (row.global) const ReferenceCell([]) else const ReferenceCell(['+01.47°']),
          const ReferenceCell([]), const ReferenceCell([]),
        ]),
    ];
    expect(rows, hasLength(15));
    final bytes = await ReferencePdf.preview(
      rows: rows,
      reviewed: {},
      date: DateTime(2026, 11, 27),
      identity: VehicleIdentity.fromInput(
        'ABCDEFGHIJKLMNOPQRSTUVWX', List.filled(80, 'W').join()),
    );
    final text = pdfPageText(bytes).single;
    expect(text, contains('EIXO DIANTEIRO'));
    expect(text, contains('EIXO TRASEIRO'));
    // Unmeasured cells are never presented as empty.
    expect(text, contains('Semi-convergência ESQ. -01.02° DIR. +01.47° Não lido Não lido'));
    expect(text, contains('Convergência total +02.37° Não lido Não lido'));
    expect(text, contains('Traço: vazio medido na fotografia.'));
    expect(text, isNot(contains('N/A')));
  });

  test('requires a printable number and accepts an uncertain numeric reading', () async {
    const invalid = ReferenceRow('Dianteiro', 'Convergência total', true, [
      ReferenceCell(['00.009']), ReferenceCell([]), ReferenceCell([]),
      ReferenceCell(['+01.00°']), ReferenceCell(['-01.00°']),
    ]);
    const uncertain = ReferenceRow('Dianteiro', 'Desalinhamento', true, [
      ReferenceCell(['02.07']), ReferenceCell([]), ReferenceCell([]),
      ReferenceCell([]), ReferenceCell([]),
    ]);
    final date = DateTime(2026, 11, 27);
    expect(ReferencePdf.canPreview([invalid], {}), isFalse);
    await expectLater(ReferencePdf.preview(rows: [invalid], reviewed: {}, date: date),
      throwsFormatException);
    expect(ReferencePdf.canPreview([uncertain], {}), isTrue);
    final bytes = await ReferencePdf.preview(rows: [uncertain], reviewed: {}, date: date);
    expect(pdfPageText(bytes).single, contains('Desalinhamento 02.07 * Não lido Não lido'));
  });

  test('no readable values or invalid edits are rejected', () async {
    expect(ReferencePdf.canPreview([empty], {}), isFalse);
    await expectLater(ReferencePdf.preview(rows: [empty], reviewed: {},
      date: DateTime(2026, 11, 27)), throwsFormatException);
    for (final reviewed in <Map<String, String?>>[{left: '01.75'}, {'unknown': '+01.00°'}]) {
      await expectLater(ReferencePdf.preview(rows: [row], reviewed: reviewed,
        date: DateTime(2026, 11, 27)), throwsFormatException);
    }
  });
}
