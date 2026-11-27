import 'corghi_reference.dart';

enum ToeConsistency { unavailable, compatible, notationDependent, divergent }

/// Diagnostic only: a nominal total is normally related to the individual
/// values. Rounding and manufacturer definitions may differ. Never infer
/// a missing value, certify a vehicle, choose units or replace OCR candidates.
ToeConsistency checkReferenceToe(Iterable<ReferenceRow> rows, String axle) {
  final total = rows.where((r) => r.axle == axle &&
      r.label == 'Convergência total' && r.global).toList();
  final halves = rows.where((r) => r.axle == axle &&
      r.label == 'Semi-convergência' && !r.global).toList();
  if (total.length != 1 || halves.length != 1 ||
      total.single.cells.length != 5 || halves.single.cells.length != 5) {
    return ToeConsistency.unavailable;
  }
  final cells = [total.single.cells[0], halves.single.cells[1], halves.single.cells[2]];
  final parts = <RegExpMatch>[];
  for (final cell in cells) {
    if (cell.candidates.isEmpty || cell.conflict || cell.needsFormatReview ||
        cell.needsSignReview || cell.needsUnitReview) {
      return ToeConsistency.unavailable;
    }
    final match = RegExp(r'^([+-])([0-9]{1,3})[.,]([0-9]{2})°$').firstMatch(cell.display);
    if (match == null) return ToeConsistency.unavailable;
    parts.add(match);
  }

  // Check both possible interpretations of the visible dot notation.
  // Two least displayed units allow independent rounding of three values.
  final outcomes = <bool>[];
  for (final base in [100, 60]) {
    final units = <int>[];
    for (final part in parts) {
      final fraction = int.parse(part.group(3)!);
      if (fraction >= base) break;
      final magnitude = int.parse(part.group(2)!) * base + fraction;
      units.add(part.group(1) == '-' ? -magnitude : magnitude);
    }
    if (units.length == 3) {
      outcomes.add((units[0] - units[1] - units[2]).abs() <= 2);
    }
  }
  if (outcomes.every((ok) => ok)) return ToeConsistency.compatible;
  if (outcomes.any((ok) => ok)) return ToeConsistency.notationDependent;
  return ToeConsistency.divergent;
}

String toeConsistencyMessage(ToeConsistency status) => switch (status) {
  ToeConsistency.unavailable =>
    'Coerência da convergência: dados insuficientes ou duvidosos.',
  ToeConsistency.compatible =>
    'Coerência da convergência: relação numérica compatível; não confirma a leitura.',
  ToeConsistency.notationDependent =>
    'Coerência da convergência: depende da notação angular; unidade por confirmar.',
  ToeConsistency.divergent =>
    'Coerência da convergência: diferença entre total e valores individuais. Verificar leitura, unidade ou referência.',
};
