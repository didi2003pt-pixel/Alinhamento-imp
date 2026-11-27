import 'dart:io';
import 'package:alignment_center/domain/measurement.dart';
import 'package:alignment_center/report/report_pdf.dart';
import 'package:flutter_test/flutter_test.dart';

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
      date: DateTime(2026, 11, 27), vehicleReference: 'DEMO', limits: limits);
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    expect(bytes.length, greaterThan(1000));
    final folder = Directory('build/report-preview');
    await folder.create(recursive: true);
    await File('${folder.path}/MULTIPNEUS-DEMO.pdf').writeAsBytes(bytes);
  });

  test('unconfirmed and empty report is rejected', () async {
    final review = ReportReview(vehicle: '', registration: '', identityConfirmed: false, rows: []);
    await expectLater(ReportPdf.preview(review: review, reportId: 'DEMO',
      date: DateTime(2026, 11, 27)), throwsStateError);
  });
}
