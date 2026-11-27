import 'package:alignment_center/corghi_reference.dart';
import 'package:alignment_center/reference_draft_store.dart';
import 'package:alignment_center/reference_pdf.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const row = ReferenceRow('Traseiro', 'Cambagem', false, [
    ReferenceCell([]), ReferenceCell(['-01.75°']), ReferenceCell(['+09.99°']),
    ReferenceCell([]), ReferenceCell([]),
  ]);
  final left = ReferenceDraftStore.key(row, 1);
  final right = ReferenceDraftStore.key(row, 2);

  test('preview includes only reviewed values, not OCR guesses', () async {
    final reviewed = <String, String?>{left: '-01.75°', right: null};
    expect(ReferencePdf.cell(row, 0, reviewed), 'N/A');
    expect(ReferencePdf.cell(row, 1, reviewed), '-01.75°');
    expect(ReferencePdf.cell(row, 2, reviewed), 'Ausente');
    expect(ReferencePdf.cell(row, 3, reviewed), 'Por rever');
    expect(ReferencePdf.cell(row, 2, {left: '-01.75°'}), 'Por rever');
    final bytes = await ReferencePdf.preview(rows: [row], reviewed: reviewed,
      date: DateTime(2026, 11, 27));
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    expect(bytes.length, greaterThan(1000));
  });

  test('empty or invalid reference reviews are rejected', () async {
    for (final reviewed in <Map<String, String?>>[{}, {left: null}, {left: '01.75'}, {'unknown': '+01.00°'}]) {
      await expectLater(ReferencePdf.preview(rows: [row], reviewed: reviewed,
        date: DateTime(2026, 11, 27)), throwsFormatException);
    }
  });
}
