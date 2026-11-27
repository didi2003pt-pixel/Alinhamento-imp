import 'package:alignment_center/corghi_reference.dart';
import 'package:alignment_center/reference_draft_store.dart';
import 'package:alignment_center/reference_pdf.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const row = ReferenceRow('Traseiro', 'Cambagem', false, [
    ReferenceCell([]), ReferenceCell(['-01.75°']), ReferenceCell(['+09.99°']),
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
    expect(ReferencePdf.cell(row, 0, {}), 'N/A');
    expect(ReferencePdf.cell(row, 1, {}), '-01.75°');
    expect(ReferencePdf.cell(row, 3, {}), '01.00 *');
    expect(ReferencePdf.cell(row, 4, {}), 'Conflito *');
    expect(ReferencePdf.cell(empty, 0, {}), 'Não lido');
    final bytes = await ReferencePdf.preview(rows: [row, empty], reviewed: {},
      date: DateTime(2026, 11, 27));
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    expect(bytes.length, greaterThan(1000));
  });

  test('malformed OCR and opposite tolerance signs are not presented as numeric values', () {
    const bad = ReferenceRow('Dianteiro', 'Cambagem', false, [
      ReferenceCell([]), ReferenceCell(['00.009']), ReferenceCell(['+00.00°']),
      ReferenceCell(['+01.00°']), ReferenceCell(['-01.00°']),
    ]);
    expect(ReferencePdf.cell(bad, 1, {}), 'Formato *');
    expect(ReferencePdf.cell(bad, 2, {}), '+00.00°');
    expect(ReferencePdf.cell(bad, 3, {}), 'Sinal *');
    expect(ReferencePdf.cell(bad, 4, {}), 'Sinal *');
    const zero = ReferenceRow('Dianteiro', 'Esterçamento', true, [
      ReferenceCell(['+43.10°']), ReferenceCell([]), ReferenceCell([]),
      ReferenceCell(['+00.00°']), ReferenceCell(['+00.00°']),
    ]);
    expect(ReferencePdf.cell(zero, 3, {}), '+00.00°');
  });

  test('optional edits override candidates, including explicit absence', () {
    final reviewed = <String, String?>{left: '-01.70°', right: null};
    expect(ReferencePdf.cell(row, 1, reviewed), '-01.70°');
    expect(ReferencePdf.cell(row, 2, reviewed), 'Ausente');
    expect(ReferencePdf.cell(row, 2, {}), '+09.99°');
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
