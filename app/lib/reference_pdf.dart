import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'app_info.dart';
import 'corghi_reference.dart';
import 'reference_draft_store.dart';
import 'report_values.dart';
import 'vehicle_identity.dart';

/// Printed documents: the CORGHI database reference values (never presented
/// as vehicle measurements) and the photograph of the aligner screen.
class ReferencePdf {
  static const red = PdfColor.fromInt(0xFFB91C24);
  static const ink = PdfColor.fromInt(0xFF1E2227);
  static const muted = PdfColor.fromInt(0xFF6B7280);
  static const line = PdfColor.fromInt(0xFFE3E5E8);
  static const zebra = PdfColor.fromInt(0xFFF6F7F8);
  static const check = PdfColor.fromInt(0xFFFFF1DC);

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

  /// The application version goes in the PDF properties only, never on the
  /// page: the client sheet carries no development text.
  static const _creator = 'MULTIPNEUS Alignment Center $appVersion+$appBuild';

  /// Client sheet of reference values: one A4 page, no photograph, no
  /// footer. Doubtful or unread cells are marked, never hidden.
  static Future<Uint8List> preview({
    required List<ReferenceRow> rows,
    required Map<String, String?> reviewed,
    required DateTime date,
    VehicleIdentity identity = const VehicleIdentity(),
    List<String> workshop = const [],
  }) async {
    final allowed = ReferenceDraftStore.keys(rows);
    if (!canPreview(rows, reviewed) ||
        reviewed.entries.any((e) => !allowed.contains(e.key) ||
          (e.value != null && !validReferenceNotation(e.value!)))) {
      throw const FormatException('Não existem valores legíveis ou há correções inválidas.');
    }
    final content = ReportContent.fromRows(rows, reviewed);
    final fonts = _Fonts();
    final doc = pw.Document(title: 'MULTIPNEUS - Valores de referência', author: 'MULTIPNEUS',
      creator: _creator);
    doc.addPage(pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(36, 32, 36, 28),
      theme: fonts.theme,
      build: (_) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          _header(fonts, workshop),
          pw.SizedBox(height: 16),
          _titleBlock(fonts, 'Valores de referência de alinhamento',
            'Especificação do fabricante · base de dados CORGHI EXACT LINEAR PLUS',
            date, identity),
          pw.SizedBox(height: 18),
          for (final section in content.sections) ...[
            _section(fonts, section),
            pw.SizedBox(height: 14),
          ],
          if (content.needsCheck || content.hasUnread) _observations(fonts),
        ],
      ),
    ));
    return doc.save();
  }

  /// The aligner screen as photographed (straightened and cropped), for
  /// screens the application does not read yet or as a printed record.
  static Future<Uint8List> photoOnly({
    required Uint8List screenPhoto,
    required DateTime date,
    VehicleIdentity identity = const VehicleIdentity(),
    List<String> workshop = const [],
    bool cropped = false,
  }) async {
    final fonts = _Fonts();
    final doc = pw.Document(title: 'MULTIPNEUS - Ecrã do alinhador', author: 'MULTIPNEUS',
      creator: _creator);
    doc.addPage(_photoPage(fonts, workshop, date, identity, screenPhoto,
      title: 'Ecrã do alinhador CORGHI',
      subtitle: cropped ? 'Fotografia do ecrã, endireitada e recortada' : 'Fotografia do ecrã'));
    return doc.save();
  }

  static pw.Page _photoPage(_Fonts fonts, List<String> workshop, DateTime date,
      VehicleIdentity identity, Uint8List photo,
      {required String title, required String subtitle}) =>
    pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(36, 32, 36, 28),
      theme: fonts.theme,
      build: (_) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          _header(fonts, workshop),
          pw.SizedBox(height: 16),
          _titleBlock(fonts, title, subtitle, date, identity),
          pw.SizedBox(height: 12),
          pw.Expanded(child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              pw.Flexible(child: pw.Container(
                decoration: pw.BoxDecoration(border: pw.Border.all(color: line, width: .8)),
                child: pw.Image(pw.MemoryImage(photo), fit: pw.BoxFit.contain),
              )),
              pw.SizedBox(height: 6),
              pw.Text('Imagem da fotografia original; os valores não foram alterados.',
                style: const pw.TextStyle(fontSize: 8.5, color: muted)),
            ],
          )),
        ],
      ),
    );

  static pw.Widget _header(_Fonts fonts, List<String> workshop) => pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
    children: [
      pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.end,
        children: [
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.RichText(text: pw.TextSpan(children: [
                pw.TextSpan(text: 'MULTI', style: pw.TextStyle(font: fonts.bold, fontSize: 24, color: ink)),
                pw.TextSpan(text: 'PNEUS', style: pw.TextStyle(font: fonts.bold, fontSize: 24, color: red)),
              ])),
              pw.Text('ALIGNMENT CENTER', style: pw.TextStyle(font: fonts.bold, fontSize: 7.5,
                color: muted, letterSpacing: 2)),
            ],
          ),
          pw.Spacer(),
          if (workshop.isNotEmpty)
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                for (final text in workshop.take(4))
                  pw.Text(text, style: const pw.TextStyle(fontSize: 8.5, color: muted)),
              ],
            ),
        ],
      ),
      pw.SizedBox(height: 8),
      pw.Container(height: 2.5, color: red),
    ],
  );

  static String _date(DateTime d) => '${d.day.toString().padLeft(2, '0')}/'
      '${d.month.toString().padLeft(2, '0')}/${d.year}';

  static pw.Widget _titleBlock(_Fonts fonts, String title, String subtitle, DateTime date,
      VehicleIdentity identity) {
    pw.Widget info(String label, String value) => pw.Padding(
      padding: const pw.EdgeInsets.only(top: 3),
      child: pw.RichText(text: pw.TextSpan(children: [
        pw.TextSpan(text: '$label  ', style: const pw.TextStyle(fontSize: 9, color: muted)),
        pw.TextSpan(text: value, style: pw.TextStyle(font: fonts.bold, fontSize: 10, color: ink)),
      ])),
    );
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(title, style: pw.TextStyle(font: fonts.bold, fontSize: 18, color: ink)),
        pw.SizedBox(height: 3),
        pw.Text(subtitle, style: const pw.TextStyle(fontSize: 9.5, color: muted)),
        pw.SizedBox(height: 8),
        info('Data', _date(date)),
        if (identity.plate.isNotEmpty) info('Matrícula', identity.plate),
        if (identity.vehicle.isNotEmpty) info('Veículo', identity.vehicle),
      ],
    );
  }

  static pw.Widget _section(_Fonts fonts, ReportSection section) {
    pw.Widget cell(String text, {int flex = 2, pw.Font? font, PdfColor color = ink,
        PdfColor? background, double size = 9.5, bool left = false}) =>
      pw.Expanded(flex: flex, child: pw.Container(
        color: background,
        padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        alignment: left ? pw.Alignment.centerLeft : pw.Alignment.center,
        child: pw.Text(text, style: pw.TextStyle(font: font ?? fonts.regular, fontSize: size, color: color)),
      ));
    pw.Widget value(ReportValue v, {int flex = 2}) => switch (v.kind) {
      ValueKind.value => cell(v.text, flex: flex, font: fonts.bold),
      ValueKind.uncertain => cell('${v.text} *', flex: flex, font: fonts.bold, background: check),
      // Not recognised: marked for verification, never shown as empty.
      ValueKind.unread => cell('Por verificar *', flex: flex, font: fonts.bold, background: check, size: 8.5),
      ValueKind.empty => cell('-', flex: flex, color: muted),
      ValueKind.blank => cell('', flex: flex),
    };
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        pw.Container(
          color: ink,
          padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          child: pw.Text('EIXO ${section.axle.toUpperCase()}',
            style: pw.TextStyle(font: fonts.bold, fontSize: 10, color: PdfColors.white, letterSpacing: 1)),
        ),
        pw.Container(
          decoration: const pw.BoxDecoration(color: zebra,
            border: pw.Border(bottom: pw.BorderSide(color: line, width: .6))),
          child: pw.Row(children: [
            cell('Parâmetro', flex: 3, font: fonts.bold, color: muted, size: 8.5, left: true),
            cell('Esquerda', font: fonts.bold, color: muted, size: 8.5),
            cell('Direita', font: fonts.bold, color: muted, size: 8.5),
            cell('Tol. -', font: fonts.bold, color: muted, size: 8.5),
            cell('Tol. +', font: fonts.bold, color: muted, size: 8.5),
          ]),
        ),
        for (var i = 0; i < section.lines.length; i++)
          pw.Container(
            decoration: pw.BoxDecoration(
              color: i.isOdd ? zebra : PdfColors.white,
              border: const pw.Border(bottom: pw.BorderSide(color: line, width: .4)),
            ),
            child: pw.Row(children: [
              cell(section.lines[i].label, flex: 3, left: true),
              if (section.lines[i].global)
                value(section.lines[i].single, flex: 4)
              else ...[
                value(section.lines[i].left),
                value(section.lines[i].right),
              ],
              value(section.lines[i].toleranceMinus),
              value(section.lines[i].tolerancePlus),
            ]),
          ),
      ],
    );
  }

  /// Only when a cell is marked: one formal line instead of explanations.
  static pw.Widget _observations(_Fonts fonts) => pw.RichText(text: pw.TextSpan(children: [
    pw.TextSpan(text: 'Observações: ', style: pw.TextStyle(font: fonts.bold, fontSize: 9.5, color: ink)),
    const pw.TextSpan(text: 'campos assinalados requerem verificação manual.',
      style: pw.TextStyle(fontSize: 9.5, color: ink)),
  ]));
}

class _Fonts {
  final regular = pw.Font.helvetica();
  final bold = pw.Font.helveticaBold();
  final italic = pw.Font.helveticaOblique();
  pw.ThemeData get theme => pw.ThemeData.withFont(base: regular, bold: bold, italic: italic);
}
