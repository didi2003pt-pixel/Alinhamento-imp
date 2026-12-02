import 'dart:typed_data';
import 'package:alignment_center/corghi_reference.dart';
import 'package:alignment_center/reference_draft_store.dart';
import 'package:alignment_center/reference_pdf.dart';
import 'package:alignment_center/vehicle_identity.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'support/pdf_content.dart';

Uint8List photo() => Uint8List.fromList(img.encodeJpg(img.Image(width: 40, height: 20)));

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
  final date = DateTime(2026, 11, 27, 14, 5);

  test('client sheet: clear title, marked doubts, no development text', () async {
    expect(ReferencePdf.canPreview([row], {}), isTrue);
    final bytes = await ReferencePdf.preview(rows: [row, empty], reviewed: {}, date: date);
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    final text = pdfPageText(bytes).single;
    expect(text, contains('Valores de referência de alinhamento'));
    expect(text, contains('Especificação do fabricante'));
    expect(text, contains('Data 27/11/2026'));
    expect(text, contains('Cambagem -01.75° +09.99° 01.00 * Por verificar *'));
    // Unread cells are marked for verification, never presented as empty.
    expect(text, contains('Ângulo de impulso Por verificar * Por verificar * Por verificar *'));
    expect(text, contains('Observações: campos assinalados requerem verificação manual.'));
    for (final removed in ['N/A', '+91.01°', 'DOCUMENTO DE TESTE', 'revistos manualmente',
        'OCR', 'leitura automática não verificada', 'Não lido', 'Versão piloto', 'piloto',
        '1/1', 'página', 'fotografia', 'Valor a confirmar', 'Alignment Center ·']) {
      expect(text, isNot(contains(removed)), reason: removed);
    }
  });

  test('invalid formats, divergences and opposite tolerance signs are never printed as numbers', () async {
    const bad = ReferenceRow('Dianteiro', 'Cambagem', false, [
      ReferenceCell([]), ReferenceCell(['00.009']), ReferenceCell(['+00.00°']),
      ReferenceCell(['+01.00°']), ReferenceCell(['-01.00°']),
    ]);
    const zero = ReferenceRow('Dianteiro', 'Esterçamento', true, [
      ReferenceCell(['+43.10°']), ReferenceCell(['-92.00°']), ReferenceCell(['-92.01°']),
      ReferenceCell(['+00.00°']), ReferenceCell(['+00.00°']),
    ]);
    final bytes = await ReferencePdf.preview(rows: [bad, zero], reviewed: {}, date: date);
    final text = pdfPageText(bytes).single;
    expect(text, contains('Cambagem Por verificar * +00.00° Por verificar * Por verificar *'));
    expect(text, contains('Esterçamento +43.10° +00.00° +00.00°'));
    expect(text, isNot(contains('92.0')));
    expect(text, isNot(contains('00.009')));
  });

  test('optional edits override readings, including explicit absence', () async {
    final reviewed = <String, String?>{left: '-01.70°', right: null};
    final bytes = await ReferencePdf.preview(rows: [row], reviewed: reviewed, date: date);
    final text = pdfPageText(bytes).single;
    expect(text, contains('Cambagem -01.70° - 01.00 *'));
    expect(text, isNot(contains('+09.99°')));
  });

  test('a parameter proven empty in the photograph is left out', () async {
    const included = ReferenceRow('Dianteiro', 'Ângulo incluso', false, [
      ReferenceCell([]), ReferenceCell([], ink: 0), ReferenceCell([], ink: 0),
      ReferenceCell([], ink: 0), ReferenceCell([], ink: 0),
    ]);
    const camber = ReferenceRow('Dianteiro', 'Cambagem', false, [
      ReferenceCell([]), ReferenceCell(['+00.00°']), ReferenceCell(['+00.00°']),
      ReferenceCell(['-01.00°']), ReferenceCell(['+01.00°']),
    ]);
    final bytes = await ReferencePdf.preview(rows: [camber, included], reviewed: {}, date: date);
    final text = pdfPageText(bytes).single;
    expect(text, contains('Cambagem +00.00° +00.00° -01.00° +01.00°'));
    expect(text, isNot(contains('Ângulo incluso')));
    // Nothing marked: no observation.
    expect(text, isNot(contains('Observações')));
  });

  test('the complete catalogue with long identification fits one A4 page', () async {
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
      rows: rows, reviewed: {}, date: date,
      identity: VehicleIdentity.fromInput('ABCDEFGHIJKLMNOPQRSTUVWX', List.filled(80, 'W').join()),
      workshop: const ['Rua de Exemplo 1, 0000-000 Localidade', 'Tel. 000 000 000',
        'email@exemplo.pt', 'Linha quatro']);
    final text = pdfPageText(bytes).single;
    expect(text, contains('EIXO DIANTEIRO'));
    expect(text, contains('EIXO TRASEIRO'));
    expect(text, contains('Semi-convergência -01.02° +01.47° Por verificar * Por verificar *'));
    expect(text, contains('Convergência total +02.37° Por verificar * Por verificar *'));
    expect(text, contains('Matrícula ABCDEFGHIJKLMNOPQRSTUVWX'));
    expect(text, contains('Tel. 000 000 000'));
    expect(text, contains('Observações: campos assinalados requerem verificação manual.'));
    expect(text, isNot(contains('N/A')));
  });

  test('the client sheet is always one page, without the screen photograph', () async {
    final bytes = await ReferencePdf.preview(rows: [row, empty], reviewed: {}, date: date,
      identity: VehicleIdentity.fromInput('AA-00-BB', 'Exemplo'));
    final pages = pdfPageText(bytes);
    expect(pages, hasLength(1));
    expect(pages.single, contains('Matrícula AA-00-BB'));
    expect(pages.single, contains('Veículo Exemplo'));
    expect(pages.single, isNot(contains('Fotografia')));
  });

  test('photo-only document for screens that are not read yet', () async {
    final bytes = await ReferencePdf.photoOnly(screenPhoto: photo(), date: date,
      identity: VehicleIdentity.fromInput('AA-00-BB', ''));
    final text = pdfPageText(bytes).single;
    expect(text, contains('Ecrã do alinhador CORGHI'));
    expect(text, isNot(contains('recortada')));
    expect(text, isNot(contains('Versão piloto')));
    expect(text, isNot(contains('1/1')));
    expect(text, contains('Matrícula AA-00-BB'));
    expect(text, isNot(contains('Valores de referência')));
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
    expect(ReferencePdf.canPreview([invalid], {}), isFalse);
    await expectLater(ReferencePdf.preview(rows: [invalid], reviewed: {}, date: date),
      throwsFormatException);
    expect(ReferencePdf.canPreview([uncertain], {}), isTrue);
    final bytes = await ReferencePdf.preview(rows: [uncertain], reviewed: {}, date: date);
    expect(pdfPageText(bytes).single, contains('Desalinhamento 02.07 * Por verificar * Por verificar *'));
  });

  test('no readable values or invalid edits are rejected', () async {
    expect(ReferencePdf.canPreview([empty], {}), isFalse);
    await expectLater(ReferencePdf.preview(rows: [empty], reviewed: {}, date: date),
      throwsFormatException);
    for (final reviewed in <Map<String, String?>>[{left: '01.75'}, {'unknown': '+01.00°'}]) {
      await expectLater(ReferencePdf.preview(rows: [row], reviewed: reviewed, date: date),
        throwsFormatException);
    }
  });
}
