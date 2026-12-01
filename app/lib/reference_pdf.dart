import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'corghi_reference.dart';
import 'reference_draft_store.dart';
import 'vehicle_identity.dart';

/// PDF preview of database references, never a customer measurement report.
class ReferencePdf {
  static const red = PdfColor.fromInt(0xFFB91C24);
  static const ink = PdfColor.fromInt(0xFF20242B);
  static const muted = PdfColor.fromInt(0xFF626A76);
  static const light = PdfColor.fromInt(0xFFF4F5F7);

  static String _cell(ReferenceRow row, int column, Map<String, String?> reviewed) {
    final key = ReferenceDraftStore.key(row, column);
    if (reviewed.containsKey(key)) return reviewed[key] ?? 'Ausente';
    final candidate = row.cells[column];
    // Only a measured absence of screen text is shown as empty. Unmeasured
    // cells keep the previous neutral dash; text present but unrecognised
    // is a read failure and is named as such.
    if (candidate.candidates.isEmpty) return candidate.hasInk == true ? 'Não lido' : '-';
    if (candidate.inkContradiction) return 'Posição *';
    if (candidate.conflict) return 'Conflito *';
    if (candidate.needsFormatReview) return 'Formato *';
    if (candidate.hasOppositeToleranceSign(column)) {
      return 'Sinal *';
    }
    final uncertain = candidate.needsSignReview || candidate.needsUnitReview;
    return uncertain ? '${candidate.display} *' : candidate.display;
  }

  static bool canPreview(List<ReferenceRow> rows, Map<String, String?> reviewed) =>
      rows.any((row) => ReferenceDraftStore.columns(row).any((column) {
        final key = ReferenceDraftStore.key(row, column);
        if (reviewed.containsKey(key)) return reviewed[key] != null;
        final candidate = row.cells[column];
        return candidate.candidates.isNotEmpty &&
            !candidate.conflict &&
            !candidate.needsFormatReview &&
            !candidate.hasOppositeToleranceSign(column);
      }));

  static Future<Uint8List> preview({
    required List<ReferenceRow> rows,
    required Map<String, String?> reviewed,
    required DateTime date,
    VehicleIdentity identity = const VehicleIdentity(),
  }) async {
    final allowed = ReferenceDraftStore.keys(rows);
    if (!canPreview(rows, reviewed) ||
        reviewed.entries.any((e) => !allowed.contains(e.key) ||
          (e.value != null && !validReferenceNotation(e.value!)))) {
      throw const FormatException('Não existem valores legíveis ou há correções inválidas.');
    }
    final bold = pw.Font.helveticaBold();
    final regular = pw.Font.helvetica();
    final doc = pw.Document(title: 'MULTIPNEUS - Referências CORGHI - Teste');
    final stamp = '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/${date.year}';
    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(32),
      theme: pw.ThemeData.withFont(base: regular, bold: bold),
      header: (_) => pw.Container(
        color: red,
        padding: const pw.EdgeInsets.all(8),
        child: pw.Center(child: pw.Text('DOCUMENTO DE TESTE - NÃO ENTREGAR AO CLIENTE',
          style: pw.TextStyle(font: bold, fontSize: 10, color: PdfColors.white))),
      ),
      footer: (context) => pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text('MULTIPNEUS | Referências técnicas - não são medições',
            style: const pw.TextStyle(fontSize: 8, color: muted)),
          pw.Text('${context.pageNumber} / ${context.pagesCount}',
            style: const pw.TextStyle(fontSize: 8, color: muted)),
        ],
      ),
      build: (_) => [
        pw.SizedBox(height: 18),
        pw.RichText(text: pw.TextSpan(children: [
          pw.TextSpan(text: 'MULTI', style: pw.TextStyle(font: bold, fontSize: 27, color: ink)),
          pw.TextSpan(text: 'PNEUS', style: pw.TextStyle(font: bold, fontSize: 27, color: red)),
        ])),
        pw.Text('ALIGNMENT CENTER', style: const pw.TextStyle(fontSize: 10, color: muted)),
        pw.SizedBox(height: 8),
        pw.Container(color: red, height: 3),
        pw.SizedBox(height: 14),
        pw.Text('Ficha de referências CORGHI', style: pw.TextStyle(font: bold, fontSize: 21, color: ink)),
        pw.SizedBox(height: 6),
        pw.Text('Pré-visualização de dados do banco. Data de geração: $stamp.',
          style: const pw.TextStyle(fontSize: 10, color: muted)),
        if (!identity.isEmpty) ...[
          pw.SizedBox(height: 8),
          pw.Container(color: light, padding: const pw.EdgeInsets.all(8),
            child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              if (identity.plate.isNotEmpty) pw.Text('Matrícula: ${identity.plate}', style: pw.TextStyle(font: bold, fontSize: 10)),
              if (identity.vehicle.isNotEmpty) pw.Text('Veículo: ${identity.vehicle}', style: const pw.TextStyle(fontSize: 10)),
              pw.Text('Identificação indicada pelo utilizador.', style: const pw.TextStyle(fontSize: 8, color: muted)),
            ])),
        ],
        pw.SizedBox(height: 8),
        pw.Text('${reviewed.length} de ${allowed.length} campos revistos manualmente. Os restantes valores são leitura automática não verificada.',
          style: const pw.TextStyle(fontSize: 10, color: ink)),
        pw.SizedBox(height: 14),
        for (final axle in ['Dianteiro', 'Traseiro']) ...[
          pw.Container(color: ink, padding: const pw.EdgeInsets.all(7),
            child: pw.Text('EIXO ${axle.toUpperCase()}',
              style: pw.TextStyle(font: bold, fontSize: 11, color: PdfColors.white))),
          _table(rows.where((row) => row.axle == axle), reviewed, regular, bold),
          pw.SizedBox(height: 12),
        ],
        pw.Container(
          color: light, padding: const pw.EdgeInsets.all(10),
          child: pw.Text('Traço: vazio na fotografia ou não medido. '
            'Não lido: texto na fotografia não reconhecido. Ausente: assinalado manualmente. '
            'Asterisco: dúvida de leitura (conflito, formato, posição ou sinal); consulte a fotografia. '
            'Os valores automáticos preservam a notação lida. Referências do banco, para testes.',
            style: const pw.TextStyle(fontSize: 9, color: muted)),
        ),
      ],
    ));
    return doc.save();
  }

  static pw.Widget _table(Iterable<ReferenceRow> rows,
      Map<String, String?> reviewed, pw.Font regular, pw.Font bold) =>
    pw.Table(
      columnWidths: const {
        0: pw.FlexColumnWidth(2.6),
        1: pw.FlexColumnWidth(3.2),
        2: pw.FlexColumnWidth(),
        3: pw.FlexColumnWidth(),
      },
      border: const pw.TableBorder(
        horizontalInside: pw.BorderSide(color: PdfColors.grey300, width: .5),
      ),
      children: [
        pw.TableRow(
          repeat: true,
          decoration: const pw.BoxDecoration(color: light),
          children: [
            _text('Parâmetro', bold, false),
            _text('Referência nominal', bold, true),
            _text('Tol. -', bold, true),
            _text('Tol. +', bold, true),
          ],
        ),
        for (final row in rows)
          pw.TableRow(children: [
            _text(row.label, regular, false),
            if (row.global)
              _text(_cell(row, 0, reviewed), regular, true)
            else
              pw.Row(children: [
                pw.Expanded(child: _text('ESQ. ${_cell(row, 1, reviewed)}', regular, true)),
                pw.Expanded(child: _text('DIR. ${_cell(row, 2, reviewed)}', regular, true)),
              ]),
            _text(_cell(row, 3, reviewed), regular, true),
            _text(_cell(row, 4, reviewed), regular, true),
          ]),
      ],
    );

  static pw.Widget _text(String value, pw.Font font, bool center) => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 6),
    child: pw.Text(value, textAlign: center ? pw.TextAlign.center : pw.TextAlign.left,
      style: pw.TextStyle(font: font, fontSize: 8, color: ink)),
  );
}
