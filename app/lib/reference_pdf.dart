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

  /// Reference values report, one A4 page, plus the screen photograph on a
  /// second page when [screenPhoto] is given.
  static Future<Uint8List> preview({
    required List<ReferenceRow> rows,
    required Map<String, String?> reviewed,
    required DateTime date,
    VehicleIdentity identity = const VehicleIdentity(),
    List<String> workshop = const [],
    Uint8List? screenPhoto,
  }) async {
    final allowed = ReferenceDraftStore.keys(rows);
    if (!canPreview(rows, reviewed) ||
        reviewed.entries.any((e) => !allowed.contains(e.key) ||
          (e.value != null && !validReferenceNotation(e.value!)))) {
      throw const FormatException('Não existem valores legíveis ou há correções inválidas.');
    }
    final content = ReportContent.fromRows(rows, reviewed);
    final fonts = _Fonts();
    final doc = pw.Document(title: 'MULTIPNEUS - Valores de referência', author: 'MULTIPNEUS');
    final pages = screenPhoto == null ? 1 : 2;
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
            'Especificação do fabricante · banco de dados CORGHI EXACT LINEAR PLUS',
            date, identity, schematic: true),
          pw.SizedBox(height: 16),
          for (final section in content.sections) ...[
            _section(fonts, section),
            pw.SizedBox(height: 12),
          ],
          if (content.needsCheck || content.hasUnread) _legend(fonts, content, screenPhoto != null),
          pw.Spacer(),
          _footer(fonts, date, 1, pages),
        ],
      ),
    ));
    if (screenPhoto != null) {
      doc.addPage(_photoPage(fonts, workshop, date, identity, screenPhoto,
        title: 'Fotografia do ecrã do alinhador', page: 2, pages: 2));
    }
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
    final doc = pw.Document(title: 'MULTIPNEUS - Ecrã do alinhador', author: 'MULTIPNEUS');
    doc.addPage(_photoPage(fonts, workshop, date, identity, screenPhoto,
      title: 'Ecrã do alinhador CORGHI', page: 1, pages: 1, withTitleBlock: true,
      subtitle: cropped ? 'Fotografia do ecrã, endireitada e recortada' : 'Fotografia do ecrã'));
    return doc.save();
  }

  static pw.Page _photoPage(_Fonts fonts, List<String> workshop, DateTime date,
      VehicleIdentity identity, Uint8List photo,
      {required String title, required int page, required int pages, bool withTitleBlock = false,
      String subtitle = 'Fotografia do ecrã'}) =>
    pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(36, 32, 36, 28),
      theme: fonts.theme,
      build: (_) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          _header(fonts, workshop),
          pw.SizedBox(height: 16),
          if (withTitleBlock)
            _titleBlock(fonts, title, subtitle, date, identity)
          else
            pw.Text(title, style: pw.TextStyle(font: fonts.bold, fontSize: 15, color: ink)),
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
          pw.SizedBox(height: 10),
          _footer(fonts, date, page, pages),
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
      VehicleIdentity identity, {bool schematic = false}) {
    pw.Widget info(String label, String value) => pw.Padding(
      padding: const pw.EdgeInsets.only(top: 3),
      child: pw.RichText(text: pw.TextSpan(children: [
        pw.TextSpan(text: '$label  ', style: const pw.TextStyle(fontSize: 9, color: muted)),
        pw.TextSpan(text: value, style: pw.TextStyle(font: fonts.bold, fontSize: 10, color: ink)),
      ])),
    );
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Expanded(child: pw.Column(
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
        )),
        if (schematic) pw.SizedBox(width: 74, height: 96, child: _VehicleSchematic(fonts)),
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
      ValueKind.unread => cell('Não lido', flex: flex, font: fonts.italic, color: muted, size: 8.5),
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

  // "Não lido" covers cells whose ink is undetermined or was not measured, so
  // the legend never claims that a value is present on the screen.
  static pw.Widget _legend(_Fonts fonts, ReportContent content, bool photo) {
    final where = photo ? 'na fotografia do ecrã, na página 2' : 'no ecrã do alinhador';
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        if (content.needsCheck)
          pw.Text('* Valor a confirmar $where.',
            style: const pw.TextStyle(fontSize: 8.5, color: muted)),
        if (content.hasUnread)
          pw.Text('Não lido: não reconhecido automaticamente; consultar $where.',
            style: const pw.TextStyle(fontSize: 8.5, color: muted)),
      ],
    );
  }

  static pw.Widget _footer(_Fonts fonts, DateTime date, int page, int pages) {
    final time = '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
    return pw.Container(
      padding: const pw.EdgeInsets.only(top: 6),
      decoration: const pw.BoxDecoration(border: pw.Border(top: pw.BorderSide(color: line, width: .6))),
      child: pw.Row(children: [
        pw.Text('MULTIPNEUS Alignment Center · ${_date(date)} $time',
          style: const pw.TextStyle(fontSize: 7.5, color: muted)),
        pw.Spacer(),
        pw.Text('${pilotRelease ? 'Versão piloto · ' : ''}$page/$pages',
          style: const pw.TextStyle(fontSize: 7.5, color: muted)),
      ]),
    );
  }
}

class _Fonts {
  final regular = pw.Font.helvetica();
  final bold = pw.Font.helveticaBold();
  final italic = pw.Font.helveticaOblique();
  pw.ThemeData get theme => pw.ThemeData.withFont(base: regular, bold: bold, italic: italic);
}

/// Top view of the vehicle: front at the top, left on the left, so the
/// table columns read the same way as the car.
class _VehicleSchematic extends pw.StatelessWidget {
  _VehicleSchematic(this.fonts);
  final _Fonts fonts;

  @override
  pw.Widget build(pw.Context context) => pw.Stack(children: [
    pw.CustomPaint(
      size: const PdfPoint(74, 96),
      painter: (canvas, size) {
        // PDF coordinates: origin bottom-left.
        const body = ReferencePdf.ink;
        canvas
          ..setStrokeColor(body)
          ..setLineWidth(1.2)
          ..drawRRect(22, 10, 30, 74, 9, 9)
          ..strokePath()
          ..setFillColor(ReferencePdf.red)
          ..drawRect(14, 62, 6, 15)
          ..drawRect(54, 62, 6, 15)
          ..fillPath()
          ..setFillColor(body)
          ..drawRect(14, 16, 6, 15)
          ..drawRect(54, 16, 6, 15)
          ..fillPath()
          ..setStrokeColor(ReferencePdf.muted)
          ..setLineWidth(.6)
          ..moveTo(20, 69.5)
          ..lineTo(54, 69.5)
          ..moveTo(20, 23.5)
          ..lineTo(54, 23.5)
          ..strokePath()
          ..setFillColor(ReferencePdf.red)
          ..moveTo(37, 94)
          ..lineTo(32, 87)
          ..lineTo(42, 87)
          ..closePath()
          ..fillPath();
      },
    ),
    pw.Positioned(left: 0, top: 41, child: pw.Text('E', style: pw.TextStyle(font: fonts.bold, fontSize: 7, color: ReferencePdf.muted))),
    pw.Positioned(right: 0, top: 41, child: pw.Text('D', style: pw.TextStyle(font: fonts.bold, fontSize: 7, color: ReferencePdf.muted))),
  ]);
}
