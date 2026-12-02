import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

/// Preview of the exact PDF snapshot; printing and sharing are offered as
/// two large buttons below it (see [PdfReportView]).
PdfPreview reportPdfPreview(Future<Uint8List> bytes) => PdfPreview(
  initialPageFormat: PdfPageFormat.a4,
  canChangePageFormat: false,
  canChangeOrientation: false,
  canDebug: false,
  useActions: false,
  allowPrinting: false,
  allowSharing: false,
  build: (_) => bytes,
);

/// A4 preview with the two operator actions. The operating system lists
/// the available printers and share targets.
class PdfReportView extends StatelessWidget {
  const PdfReportView({super.key, required this.bytes, required this.fileName});
  final Future<Uint8List> bytes;
  final String fileName;

  @override
  Widget build(BuildContext context) => Column(children: [
    Expanded(child: reportPdfPreview(bytes)),
    SafeArea(top: false, child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      child: Row(children: [
        Expanded(child: FilledButton.icon(
          key: const Key('print-report'),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
          onPressed: () async => Printing.layoutPdf(name: fileName, onLayout: (_) => bytes),
          icon: const Icon(Icons.print_outlined),
          label: const Text('Imprimir', style: TextStyle(fontSize: 17)),
        )),
        const SizedBox(width: 12),
        Expanded(child: OutlinedButton.icon(
          key: const Key('share-report'),
          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(56)),
          onPressed: () async => Printing.sharePdf(bytes: await bytes, filename: fileName),
          icon: const Icon(Icons.share_outlined),
          label: const Text('Partilhar', style: TextStyle(fontSize: 17)),
        )),
      ]),
    )),
  ]);
}

String reportFileName(DateTime date, {String plate = ''}) {
  String two(int v) => v.toString().padLeft(2, '0');
  final stamp = '${date.year}${two(date.month)}${two(date.day)}-${two(date.hour)}${two(date.minute)}';
  final safePlate = plate.replaceAll(RegExp(r'[^A-Za-z0-9]'), '');
  return 'MULTIPNEUS-$stamp${safePlate.isEmpty ? '' : '-$safePlate'}.pdf';
}
