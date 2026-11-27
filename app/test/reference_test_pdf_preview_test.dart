import 'dart:typed_data';
import 'package:alignment_center/reference_test_pdf_preview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';

void main() {
  test('test PDF preview offers native sharing and printing of the exact snapshot', () async {
    final bytes = Uint8List.fromList('%PDF-test'.codeUnits);
    final preview = referenceTestPdfPreview(Future.value(bytes));
    expect(preview.allowPrinting, isTrue);
    expect(preview.allowSharing, isTrue);
    expect(preview.canChangePageFormat, isFalse);
    expect(preview.canChangeOrientation, isFalse);
    expect(preview.pdfFileName, 'MULTIPNEUS-REFERENCIAS-TESTE.pdf');
    expect(await preview.build(PdfPageFormat.a4), same(bytes));
  });
}
