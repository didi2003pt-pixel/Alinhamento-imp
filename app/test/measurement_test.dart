import 'package:alignment_center/domain/measurement.dart';
import 'package:flutter_test/flutter_test.dart';

const finalToe = MeasurementKey(Axle.front, Position.left, Parameter.toe, Phase.finalMeasurement);
const initialToe = MeasurementKey(Axle.front, Position.left, Parameter.toe, Phase.initial);
Measurement row({MeasurementKey key = finalToe, String? raw = '-0.10°',
  AngleFormat? format = AngleFormat.decimalDegrees,
  EvidenceKind evidence = EvidenceKind.measurement, bool confirmed = true}) =>
    Measurement(key: key, captureId: 'test-capture', evidence: evidence,
      raw: raw, format: format, confirmed: confirmed);
ReportReview review(List<Measurement> rows) =>
    ReportReview(vehicle: 'Veículo fictício', registration: 'TESTE',
      identityConfirmed: true, rows: rows);

void main() {
  test('preserves negative sign and zero, supports decimal comma', () {
    final a = Angle.parse('-0,10°', AngleFormat.decimalDegrees)!;
    expect(a.raw, '-0,10°');
    expect(a.milliArcSeconds, -360000);
    expect(Angle.parse('+0.00°', AngleFormat.decimalDegrees)!.milliArcSeconds, 0);
  });
  test('requires explicit notation; no automatic decimal/minutes guess', () {
    expect(Angle.parse('6.20°', AngleFormat.degreesMinutes), isNull);
    expect(Angle.parse('6.20', AngleFormat.decimalDegrees), isNull);
    expect(Angle.parse('-0° 30′', AngleFormat.degreesMinutes)!.milliArcSeconds, -1800000);
    expect(Angle.parse("1° 75'", AngleFormat.degreesMinutes), isNull);
    expect(Angle.parse('180.001°', AngleFormat.decimalDegrees), isNull);
  });
  test('reference and unverified evidence block review', () {
    expect(review([row(evidence: EvidenceKind.reference)]).canProceedToReportReview, isFalse);
    expect(review([row(evidence: EvidenceKind.unverified)]).canProceedToReportReview, isFalse);
    expect(review([row(confirmed: false)]).canProceedToReportReview, isFalse);
    expect(review([row(format: null)]).canProceedToReportReview, isFalse);
  });
  test('missing is not zero; initial may be explicitly absent', () {
    expect(review([row(raw: null)]).canProceedToReportReview, isFalse);
    expect(review([row(raw: '0.00°')]).canProceedToReportReview, isTrue);
    expect(review([row(), row(key: initialToe, raw: null)]).canProceedToReportReview, isTrue);
    expect(review([row(key: initialToe)]).canProceedToReportReview, isFalse);
  });
  test('duplicate and invalid global position are blocked', () {
    expect(review([row(), row()]).canProceedToReportReview, isFalse);
    const invalid = MeasurementKey(Axle.rear, Position.left, Parameter.thrustAngle, Phase.finalMeasurement);
    expect(review([row(key: invalid)]).canProceedToReportReview, isFalse);
  });
  test('tolerance inclusive bounds only with verified matching reference', () {
    final limits = VerifiedLimits(minimum: Angle.parse('-0.10°', AngleFormat.decimalDegrees)!,
      maximum: Angle.parse('+0.10°', AngleFormat.decimalDegrees)!,
      key: finalToe, vehicleReference: 'test-vehicle', confirmed: true);
    expect(limits.evaluate(row(), 'test-vehicle'), ToleranceStatus.within);
    expect(limits.evaluate(row(raw: '-0.11°'), 'test-vehicle'), ToleranceStatus.outside);
    expect(limits.evaluate(row(), 'other'), ToleranceStatus.unavailable);
    expect(limits.evaluate(row(confirmed: false), 'test-vehicle'), ToleranceStatus.unavailable);
  });
}
