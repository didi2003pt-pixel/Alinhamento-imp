/// Pure domain model. OCR output is evidence, never a confirmed measurement.
enum AngleFormat { decimalDegrees, degreesMinutes }
enum Axle { front, rear }
enum Position { left, right, total }
enum Parameter { toe, camber, caster, kingPin, setback, thrustAngle }
enum Phase { initial, finalMeasurement, reference }
enum EvidenceKind { reference, unverified, measurement }
enum ToleranceStatus { unavailable, within, outside }

class Angle {
  const Angle._(this.raw, this.format, this.milliArcSeconds);
  final String raw;
  final AngleFormat format;
  // Integer arithmetic preserves exact thousandths of a degree and whole minutes.
  final int milliArcSeconds;

  static Angle? parse(String raw, AngleFormat format) {
    final text = raw.trim().replaceAll('−', '-');
    if (format == AngleFormat.decimalDegrees) {
      final match = RegExp(r'^([+-]?)([0-9]{1,3})(?:[.,]([0-9]{1,3}))?\s*°$').firstMatch(text);
      if (match == null) return null;
      final degrees = int.parse(match.group(2)!);
      final fraction = int.parse((match.group(3) ?? '').padRight(3, '0'));
      if (degrees > 180 || (degrees == 180 && fraction != 0)) return null;
      final units = (degrees * 1000 + fraction) * 3600;
      return Angle._(raw, format, match.group(1) == '-' ? -units : units);
    }
    // A dotted number is NOT silently interpreted as degrees/minutes.
    final match = RegExp(r"""^([+-]?)([0-9]{1,3})\s*°\s*([0-9]{1,2})\s*['′]$""").firstMatch(text);
    if (match == null) return null;
    final degrees = int.parse(match.group(2)!);
    final minutes = int.parse(match.group(3)!);
    if (minutes >= 60 || degrees > 180 || (degrees == 180 && minutes != 0)) return null;
    final units = degrees * 3600000 + minutes * 60000;
    return Angle._(raw, format, match.group(1) == '-' ? -units : units);
  }
}

class MeasurementKey {
  const MeasurementKey(this.axle, this.position, this.parameter, this.phase);
  final Axle axle;
  final Position position;
  final Parameter parameter;
  final Phase phase;

  bool get isValid {
    if (parameter == Parameter.thrustAngle) {
      return axle == Axle.rear && position == Position.total;
    }
    if (parameter == Parameter.setback) return position == Position.total;
    if (parameter == Parameter.caster || parameter == Parameter.kingPin) {
      return axle == Axle.front && position != Position.total;
    }
    if (parameter == Parameter.camber) return position != Position.total;
    return true;
  }

  @override
  bool operator ==(Object other) =>
      other is MeasurementKey &&
      axle == other.axle && position == other.position &&
      parameter == other.parameter && phase == other.phase;
  @override
  int get hashCode => Object.hash(axle, position, parameter, phase);
}

class Measurement {
  const Measurement({
    required this.key,
    required this.captureId,
    required this.evidence,
    required this.raw,
    required this.format,
    required this.confirmed,
  });
  final MeasurementKey key;
  final String captureId;
  final EvidenceKind evidence;
  final String? raw;
  final AngleFormat? format;
  final bool confirmed;

  Angle? get angle {
    final source = raw;
    final unit = format;
    return source == null || unit == null ? null : Angle.parse(source, unit);
  }

  bool get isConfirmedMeasurement =>
      key.isValid && key.phase != Phase.reference &&
      evidence == EvidenceKind.measurement && captureId.trim().isNotEmpty &&
      confirmed && angle != null;
}

class VerifiedLimits {
  const VerifiedLimits({
    required this.minimum,
    required this.maximum,
    required this.key,
    required this.vehicleReference,
    required this.confirmed,
  });
  final Angle minimum;
  final Angle maximum;
  final MeasurementKey key;
  final String vehicleReference;
  final bool confirmed;

  ToleranceStatus evaluate(Measurement row, String selectedVehicleReference) {
    final value = row.angle;
    if (!confirmed || !row.isConfirmedMeasurement || value == null ||
        key != row.key || selectedVehicleReference.trim().isEmpty ||
        vehicleReference != selectedVehicleReference ||
        minimum.milliArcSeconds > maximum.milliArcSeconds) {
      return ToleranceStatus.unavailable;
    }
    return value.milliArcSeconds >= minimum.milliArcSeconds &&
            value.milliArcSeconds <= maximum.milliArcSeconds
        ? ToleranceStatus.within
        : ToleranceStatus.outside;
  }
}

/// Minimal future report gate. Not yet connected to OCR or PDF generation.
/// Missing initial measurements may be explicitly marked absent; no invented zero.
class ReportReview {
  ReportReview({required this.vehicle, required this.registration,
    required this.identityConfirmed, required Iterable<Measurement> rows})
      : rows = List.unmodifiable(rows);
  final String vehicle;
  final String registration;
  final bool identityConfirmed;
  final List<Measurement> rows;

  List<String> get blockers {
    final errors = <String>[];
    if (!identityConfirmed || vehicle.trim().isEmpty || registration.trim().isEmpty) {
      errors.add('Identificação do veículo por confirmar.');
    }
    final keys = <MeasurementKey>{};
    var hasFinal = false;
    for (final row in rows) {
      if (!keys.add(row.key)) errors.add('Parâmetro duplicado.');
      if (!row.key.isValid) errors.add('Posição ou eixo incompatível.');
      if (row.key.phase == Phase.reference || row.evidence != EvidenceKind.measurement ||
          row.captureId.trim().isEmpty) {
        errors.add('Origem não confirmada como medição.');
      }
      if (row.raw == null) {
        if (row.key.phase != Phase.initial || !row.confirmed) {
          errors.add('Medição ausente ou por confirmar.');
        }
      } else if (!row.isConfirmedMeasurement) {
        errors.add('Valor ou unidade por confirmar.');
      }
      if (row.key.phase == Phase.finalMeasurement && row.isConfirmedMeasurement) {
        hasFinal = true;
      }
    }
    if (!hasFinal) errors.add('Sem medições finais confirmadas.');
    return List.unmodifiable(errors);
  }
  bool get canProceedToReportReview => blockers.isEmpty;
}
