import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

/// Both entry points export the same PDF snapshot, with its test watermark.
/// The OS handles available share targets and printers on explicit user action.
PdfPreview referenceTestPdfPreview(Future<Uint8List> bytes) => PdfPreview(
  initialPageFormat: PdfPageFormat.a4,
  canChangePageFormat: false,
  canChangeOrientation: false,
  allowPrinting: true,
  allowSharing: true,
  pdfFileName: 'MULTIPNEUS-REFERENCIAS-TESTE.pdf',
  build: (_) => bytes,
);
