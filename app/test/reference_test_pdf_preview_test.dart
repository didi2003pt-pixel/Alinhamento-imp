import 'dart:typed_data';
import 'package:alignment_center/reference_test_pdf_preview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';

void main() {
  test('preview shows the exact snapshot; print and share are separate large buttons', () async {
    final bytes = Uint8List.fromList('%PDF-test'.codeUnits);
    final preview = reportPdfPreview(Future.value(bytes));
    expect(preview.useActions, isFalse);
    expect(preview.canChangePageFormat, isFalse);
    expect(preview.canChangeOrientation, isFalse);
    expect(await preview.build(PdfPageFormat.a4), same(bytes));
  });

  test('file names carry date, time and a sanitised plate', () {
    final date = DateTime(2026, 12, 2, 9, 5);
    expect(reportFileName(date), 'MULTIPNEUS-20261202-0905.pdf');
    expect(reportFileName(date, plate: 'AA-00/BB'), 'MULTIPNEUS-20261202-0905-AA00BB.pdf');
  });
}
