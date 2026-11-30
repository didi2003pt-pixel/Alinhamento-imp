import 'dart:io';
import 'package:alignment_center/domain/measurement.dart';
import 'package:alignment_center/report/report_pdf.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/pdf_content.dart';

Measurement sample(Axle axle, Position position, Parameter parameter, Phase phase, String? raw) =>
    Measurement(key: MeasurementKey(axle, position, parameter, phase),
      captureId: 'DEMO', evidence: EvidenceKind.measurement,
      raw: raw, format: AngleFormat.decimalDegrees, confirmed: true);

void main() {
  test('generates an explicitly experimental PDF from synthetic reviewed data', () async {
    final rows = <Measurement>[];
    for (final axle in Axle.values) {
      for (final position in [Position.left, Position.right]) {
        rows.add(sample(axle, position, Parameter.toe, Phase.initial, '-0.25°'));
        rows.add(sample(axle, position, Parameter.toe, Phase.finalMeasurement, '+0.05°'));
        rows.add(sample(axle, position, Parameter.camber, Phase.initial, '-0.80°'));
        rows.add(sample(axle, position, Parameter.camber, Phase.finalMeasurement, '-0.80°'));
      }
      rows.add(sample(axle, Position.total, Parameter.toe, Phase.initial, '-0.50°'));
      rows.add(sample(axle, Position.total, Parameter.toe, Phase.finalMeasurement, '+0.10°'));
    }
    for (final position in [Position.left, Position.right]) {
      rows.add(sample(Axle.front, position, Parameter.caster, Phase.finalMeasurement, '+6.20°'));
    }
    rows.add(sample(Axle.rear, Position.total, Parameter.thrustAngle, Phase.finalMeasurement, '0.00°'));
    final review = ReportReview(vehicle: 'Veículo fictício - demonstração', registration: 'DEMO',
      identityConfirmed: true, rows: rows);
    final limits = <MeasurementKey, VerifiedLimits>{};
    for (final row in rows) {
      if (row.key.phase == Phase.finalMeasurement && row.key.parameter == Parameter.toe) {
        limits[row.key] = VerifiedLimits(minimum: Angle.parse('-0.20°', AngleFormat.decimalDegrees)!,
          maximum: Angle.parse('+0.20°', AngleFormat.decimalDegrees)!,
          key: row.key, vehicleReference: 'DEMO', confirmed: true);
      }
    }
    final bytes = await ReportPdf.preview(review: review, reportId: 'DEMO-001',
      date: DateTime(2026, 11, 27, 9, 5), vehicleReference: 'DEMO', limits: limits);
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    final text = pdfPageText(bytes).join(' ');
    expect(text, contains('PRÉ-VISUALIZAÇÃO / NÃO ENTREGAR AO CLIENTE'));
    expect(text, contains('27/11/2026 09:05'));
    expect(text, contains('Antes Depois'));
    expect(text, contains('Convergência GLOBAL -0.50° +0.10° -0.20° / +0.20° Dentro'));
    expect(text, contains('Ângulo de avanço DIR. - +6.20° - -'));
    expect(text, isNot(contains('N/D')));
    final folder = Directory('build/report-preview');
    await folder.create(recursive: true);
    await File('${folder.path}/MULTIPNEUS-DEMO.pdf').writeAsBytes(bytes);
  });

  test('final-only preview omits the initial phase and shows only verified limits', () async {
    final rear = sample(Axle.rear, Position.total, Parameter.thrustAngle,
      Phase.finalMeasurement, '+00.00°');
    final diagnosis = sample(Axle.front, Position.left, Parameter.kingPin,
      Phase.finalMeasurement, '-03.20°');
    final toe = sample(Axle.front, Position.total, Parameter.toe,
      Phase.finalMeasurement, '+0.41°');
    final missing = sample(Axle.front, Position.total, Parameter.toe, Phase.initial, null);
    final review = ReportReview(
      vehicle: 'Veículo fictício', registration: 'DEMO', identityConfirmed: true,
      rows: [rear, diagnosis, toe, missing],
    );
    final bounds = {
      for (final row in [rear, toe])
        row.key: VerifiedLimits(
          minimum: Angle.parse('-0.18°', AngleFormat.decimalDegrees)!,
          maximum: Angle.parse('+0.26°', AngleFormat.decimalDegrees)!,
          key: row.key,
          vehicleReference: row == toe ? 'DEMO' : 'OUTRA-REFERÊNCIA',
          confirmed: true,
        ),
    };
    final bytes = await ReportPdf.preview(
      review: review, reportId: 'DEMO-002', date: DateTime(2026, 11, 27, 16, 5),
      vehicleReference: 'DEMO', limits: bounds,
    );
    final text = pdfPageText(bytes).single;
    expect(text, contains('Medições finais disponíveis.'));
    expect(text, isNot(contains('Antes')));
    expect(text, contains('Convergência GLOBAL +0.41° -0.18° / +0.26° Fora'));
    expect(text, contains('Inclinação King Pin ESQ. -03.20° - -'));
    final rearText = text.split('EIXO TRASEIRO').last;
    expect(rearText, contains('Ângulo de impulso GLOBAL +00.00°'));
    expect(rearText, isNot(contains('Estado final')));
    expect(rearText, isNot(contains('-0.18°')));
  });

  test('unconfirmed and empty report is rejected', () async {
    final review = ReportReview(vehicle: '', registration: '', identityConfirmed: false, rows: []);
    await expectLater(ReportPdf.preview(review: review, reportId: 'DEMO',
      date: DateTime(2026, 11, 27)), throwsStateError);
  });

  test('full report and legend fit a page with long vehicle identification', () async {
    final rows = [
      for (final axle in Axle.values)
        for (final position in Position.values)
          for (final parameter in Parameter.values)
            for (final phase in [Phase.initial, Phase.finalMeasurement])
              if (MeasurementKey(axle, position, parameter, phase).isValid)
                sample(axle, position, parameter, phase, '+170.999°'),
    ];
    expect(rows, hasLength(34));
    final report = await ReportPdf.preview(
      review: ReportReview(
        vehicle: List.filled(80, 'W').join(), registration: 'ABCDEFGHIJKLMNOPQRSTUVWX',
        identityConfirmed: true, rows: rows,
      ),
      reportId: 'DEMO-PDF-STRESS-002',
      date: DateTime(2026, 11, 27, 16, 5),
      vehicleReference: 'DEMO',
      limits: {
        for (final row in rows.where((row) => row.key.phase == Phase.finalMeasurement))
          row.key: VerifiedLimits(
            minimum: Angle.parse('-179.999°', AngleFormat.decimalDegrees)!,
            maximum: Angle.parse('+179.999°', AngleFormat.decimalDegrees)!,
            key: row.key,
            vehicleReference: 'DEMO',
            confirmed: true,
          ),
      },
    );
    final text = pdfPageText(report).single;
    expect(text, contains('EIXO DIANTEIRO'));
    expect(text, contains('EIXO TRASEIRO'));
    expect(text, contains('LEGENDA E LIMITAÇÕES'));
    expect(RegExp(r'\+170\.999°').allMatches(text), hasLength(34));
  });
}
