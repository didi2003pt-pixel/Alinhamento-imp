import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../domain/measurement.dart';

/// Preview only. Issuance remains disabled until the real CORGHI parser,
/// complete review, brand/contact data and persistence are validated.
class ReportPdf {
  static const _red = PdfColor.fromInt(0xFFB91C24);
  static const _ink = PdfColor.fromInt(0xFF20242B);
  static const _muted = PdfColor.fromInt(0xFF626A76);
  static const _light = PdfColor.fromInt(0xFFF4F5F7);
  static const _line = PdfColor.fromInt(0xFFE0E3E7);
  static const _green = PdfColor.fromInt(0xFF176B36);

  static Future<Uint8List> preview({
    required ReportReview review,
    required String reportId,
    required DateTime date,
    String vehicleReference = '',
    Map<MeasurementKey, VerifiedLimits> limits = const {},
  }) async {
    if (!review.canProceedToReportReview) {
      throw StateError(review.blockers.join(' '));
    }
    if (reportId.trim().isEmpty) {
      throw ArgumentError.value(reportId, 'reportId', 'Identificador obrigatório');
    }
    final doc = pw.Document(title: 'MULTIPNEUS - Pré-visualização de alinhamento',
      author: 'MULTIPNEUS Alignment Center');
    final regular = pw.Font.helvetica();
    final bold = pw.Font.helveticaBold();
    final rows = {for (final row in review.rows) row.key: row};
    String twoDigits(int value) => value.toString().padLeft(2, '0');
    final dateText = '${twoDigits(date.day)}/${twoDigits(date.month)}/${date.year}'
        '  ${twoDigits(date.hour)}:${twoDigits(date.minute)}';
    final hasInitial = review.rows.any((row) =>
        row.key.phase == Phase.initial && row.isConfirmedMeasurement);
    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(32, 30, 32, 30),
      theme: pw.ThemeData.withFont(base: regular, bold: bold),
      header: (_) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Container(
            color: _red,
            padding: const pw.EdgeInsets.symmetric(vertical: 7, horizontal: 10),
            child: pw.Text('PRÉ-VISUALIZAÇÃO / NÃO ENTREGAR AO CLIENTE',
              style: pw.TextStyle(font: bold, fontSize: 9, color: PdfColors.white),
              textAlign: pw.TextAlign.center),
          ),
          pw.SizedBox(height: 13),
        ],
      ),
      footer: (context) => pw.Column(
        children: [
          pw.Divider(color: _line),
          pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
            pw.Text('MULTIPNEUS  |  Alignment Center  |  Pré-visualização',
              style: const pw.TextStyle(fontSize: 8, color: _muted)),
            pw.Text('${context.pageNumber} / ${context.pagesCount}',
              style: const pw.TextStyle(fontSize: 8, color: _muted)),
          ]),
        ],
      ),
      build: (_) => [
        pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Expanded(child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.RichText(text: pw.TextSpan(children: [
                pw.TextSpan(text: 'MULTI', style: pw.TextStyle(font: bold, fontSize: 27, color: _ink)),
                pw.TextSpan(text: 'PNEUS', style: pw.TextStyle(font: bold, fontSize: 27, color: _red)),
              ])),
              pw.Text('A L I G N M E N T   C E N T E R',
                style: const pw.TextStyle(fontSize: 9, color: _muted)),
            ],
          )),
          pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
            pw.Text('DOCUMENTO DE TESTE', style: pw.TextStyle(font: bold, fontSize: 9, color: _red)),
            pw.SizedBox(height: 4),
            pw.Text('N.º $reportId', style: const pw.TextStyle(fontSize: 10, color: _ink)),
            pw.Text(dateText, style: const pw.TextStyle(fontSize: 10, color: _muted)),
          ]),
        ]),
        pw.SizedBox(height: 10),
        pw.Container(height: 3, color: _red),
        pw.SizedBox(height: 15),
        pw.Text('Relatório de alinhamento de direção',
          style: pw.TextStyle(font: bold, fontSize: 22, color: _ink)),
        pw.SizedBox(height: 5),
        pw.Text(hasInitial
            ? 'Medições antes e depois da intervenção, quando disponíveis.'
            : 'Medições finais disponíveis.',
          style: const pw.TextStyle(fontSize: 10, color: _muted)),
        pw.SizedBox(height: 15),
        pw.Container(
          decoration: pw.BoxDecoration(color: _light, border: pw.Border.all(color: _line)),
          padding: const pw.EdgeInsets.all(12),
          child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.center, children: [
            pw.Expanded(child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              _label('MATRÍCULA', bold),
              pw.Text(review.registration, style: pw.TextStyle(font: bold, fontSize: 19, color: _ink)),
              pw.SizedBox(height: 8),
              _label('VEÍCULO', bold),
              pw.Text(review.vehicle, style: const pw.TextStyle(fontSize: 12, color: _ink)),
              pw.SizedBox(height: 7),
              _label('EQUIPAMENTO', bold),
              pw.Text('CORGHI EXACT LINEAR PLUS', style: const pw.TextStyle(fontSize: 10, color: _ink)),
            ])),
            pw.SizedBox(width: 14),
            pw.Column(children: [
              pw.SvgImage(svg: _vehicleSvg, width: 103, height: 85),
              pw.Text('Vista esquemática', style: const pw.TextStyle(fontSize: 8, color: _muted)),
            ]),
          ]),
        ),
        pw.SizedBox(height: 14),
        for (final axle in Axle.values) ...[
          pw.Container(
            padding: const pw.EdgeInsets.fromLTRB(8, 6, 8, 6),
            color: _ink,
            child: pw.Row(children: [
              pw.Text(axle == Axle.front ? 'EIXO DIANTEIRO' : 'EIXO TRASEIRO',
                style: pw.TextStyle(font: bold, fontSize: 11, color: PdfColors.white)),
            ]),
          ),
          _table(axle, rows, limits, vehicleReference, bold),
          pw.SizedBox(height: 12),
        ],
        pw.Container(
          padding: const pw.EdgeInsets.all(9),
          decoration: pw.BoxDecoration(color: _light, border: pw.Border.all(color: _line)),
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Text('LEGENDA E LIMITAÇÕES', style: pw.TextStyle(font: bold, fontSize: 9, color: _ink)),
            pw.SizedBox(height: 4),
            pw.Text('Dentro e Fora aplicam-se quando existem limites absolutos confirmados para o veículo e o parâmetro. O traço indica informação indisponível.',
              style: const pw.TextStyle(fontSize: 9, color: _muted)),
            pw.SizedBox(height: 4),
            pw.Text('Documento experimental. Parâmetros não apresentados não foram avaliados. Não certifica a segurança ou a qualidade do alinhamento.',
              style: const pw.TextStyle(fontSize: 9, color: _muted)),
          ]),
        ),
      ],
    ));
    return doc.save();
  }

  static pw.Widget _label(String text, pw.Font bold) => pw.Text(text,
      style: pw.TextStyle(font: bold, fontSize: 8, color: _muted));

  static String _parameter(Parameter parameter) => switch (parameter) {
    Parameter.toe => 'Convergência',
    Parameter.camber => 'Cambagem',
    Parameter.caster => 'Ângulo de avanço',
    Parameter.kingPin => 'Inclinação King Pin',
    Parameter.setback => 'Desalinhamento',
    Parameter.thrustAngle => 'Ângulo de impulso',
  };

  static String _position(Position position) => switch (position) {
    Position.left => 'ESQ.',
    Position.right => 'DIR.',
    Position.total => 'GLOBAL',
  };

  static String _display(Measurement? row) {
    final raw = row?.raw;
    return raw == null ? '-' : _notation(raw);
  }

  static String _notation(String raw) {
    // Built-in PDF fonts support Latin-1. Normalize only equivalent glyphs
    // for presentation; the original OCR/measurement string stays unchanged.
    return raw.trim().replaceAll('−', '-').replaceAll('′', "'");
  }

  static pw.Widget _cell(String text, {pw.Font? font, PdfColor color = _ink,
    pw.TextAlign align = pw.TextAlign.left}) =>
      pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: pw.Text(text, textAlign: align,
          style: pw.TextStyle(font: font, fontSize: 9, color: color)),
      );

  static pw.Widget _table(Axle axle, Map<MeasurementKey, Measurement> rows,
      Map<MeasurementKey, VerifiedLimits> limits, String reference, pw.Font bold) {
    final lines = <({
      Parameter parameter,
      Position position,
      Measurement? before,
      Measurement? after,
      VerifiedLimits? bounds,
      ToleranceStatus status,
    })>[];
    for (final parameter in Parameter.values) {
      for (final position in Position.values) {
        final beforeKey = MeasurementKey(axle, position, parameter, Phase.initial);
        final afterKey = MeasurementKey(axle, position, parameter, Phase.finalMeasurement);
        final before = rows[beforeKey];
        final after = rows[afterKey];
        if (before?.raw == null && after == null) continue;
        final bounds = limits[afterKey];
        final status = after == null
            ? ToleranceStatus.unavailable
            : bounds?.evaluate(after, reference) ?? ToleranceStatus.unavailable;
        lines.add((
          parameter: parameter,
          position: position,
          before: before,
          after: after,
          bounds: status == ToleranceStatus.unavailable ? null : bounds,
          status: status,
        ));
      }
    }
    if (lines.isEmpty) {
      return pw.Padding(padding: const pw.EdgeInsets.all(8),
        child: pw.Text('Sem medições disponíveis neste eixo.',
          style: const pw.TextStyle(fontSize: 10, color: _muted)));
    }
    final hasInitial = lines.any((line) => line.before?.raw != null);
    final hasFinal = lines.any((line) => line.after != null);
    final hasLimits = lines.any((line) => line.bounds != null);
    const center = pw.TextAlign.center;
    final widths = <double>[
      2.2, 1,
      if (hasInitial) 1.15,
      if (hasFinal) 1.15,
      if (hasLimits) ...[1.65, 1.1],
    ];
    return pw.Table(
      columnWidths: {
        for (var index = 0; index < widths.length; index++)
          index: pw.FlexColumnWidth(widths[index]),
      },
      border: const pw.TableBorder(horizontalInside: pw.BorderSide(color: _line, width: 0.5)),
      children: [
        pw.TableRow(repeat: true, decoration: const pw.BoxDecoration(color: _light), children: [
          _cell('Parâmetro', font: bold),
          _cell('Posição', font: bold),
          if (hasInitial) _cell('Antes', font: bold, align: center),
          if (hasFinal) _cell('Depois', font: bold, align: center),
          if (hasLimits) ...[
            _cell('Limites (mín. / máx.)', font: bold, align: center),
            _cell('Estado final', font: bold, align: center),
          ],
        ]),
        for (final line in lines)
          pw.TableRow(children: [
            _cell(_parameter(line.parameter)),
            _cell(_position(line.position), color: _muted),
            if (hasInitial) _cell(_display(line.before), align: center),
            if (hasFinal) _cell(_display(line.after), font: bold, align: center),
            if (hasLimits) ...[
              _cell(_displayLimits(line.bounds), align: center),
              _statusCell(line.status, bold),
            ],
          ]),
      ],
    );
  }

  static String _displayLimits(VerifiedLimits? bounds) => bounds == null
      ? '-'
      : '${_notation(bounds.minimum.raw)} / ${_notation(bounds.maximum.raw)}';

  static pw.Widget _statusCell(ToleranceStatus status, pw.Font bold) {
    final (label, color) = switch (status) {
      ToleranceStatus.within => ('Dentro', _green),
      ToleranceStatus.outside => ('Fora', _red),
      ToleranceStatus.unavailable => ('-', _muted),
    };
    return _cell(label, font: bold, color: color, align: pw.TextAlign.center);
  }

  static const _vehicleSvg = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 124 102">
  <rect x="44" y="5" width="36" height="92" rx="13" fill="#E0E3E7" stroke="#626A76" stroke-width="1.5"/>
  <rect x="49" y="25" width="26" height="17" rx="3" fill="#AEB6C0"/>
  <rect x="49" y="65" width="26" height="14" rx="3" fill="#AEB6C0"/>
  <line x1="31" y1="24" x2="93" y2="24" stroke="#626A76" stroke-width="3"/>
  <line x1="31" y1="78" x2="93" y2="78" stroke="#626A76" stroke-width="3"/>
  <rect x="30" y="12" width="12" height="24" rx="3" fill="#20242B"/>
  <rect x="82" y="12" width="12" height="24" rx="3" fill="#20242B"/>
  <rect x="30" y="66" width="12" height="24" rx="3" fill="#20242B"/>
  <rect x="82" y="66" width="12" height="24" rx="3" fill="#20242B"/>
  <path d="M17 24h9 M17 78h9 M98 24h9 M98 78h9" fill="none" stroke="#B91C24" stroke-width="2"/>
</svg>''';
}
