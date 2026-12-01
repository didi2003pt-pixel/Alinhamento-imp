import 'package:alignment_center/corghi_reference.dart';
import 'package:alignment_center/reference_draft_store.dart';

/// Independent visual transcription of one source cell. [value] is null when
/// the photograph shows nothing in an applicable position.
class TruthCell {
  const TruthCell(this.axle, this.label, this.column, this.value);
  final String axle;
  final String label;
  final int column;
  final String? value;
  String get key => '$axle|$label|$column';
}

/// What the application presented for one cell, from live rows or from the
/// `result` section of an exported device trace.
class CellOutcome {
  const CellOutcome(this.display, {required this.review, required this.read,
      required this.empty});
  final String display;
  final bool review;
  final bool read;
  final bool empty;
  bool get conflict => display == 'Conflito';

  factory CellOutcome.of(ReferenceCell cell, int column) => CellOutcome(
    cell.emptyAtSource ? '' : cell.display,
    review: cell.needsReview(column), read: cell.candidates.isNotEmpty,
    empty: cell.emptyAtSource);

  /// Device result of a trace. Traces before 0.3.0-pilot.3 have no
  /// `evidence`; they used a single 3 % ink threshold.
  factory CellOutcome.fromTrace(Map<String, Object?> cell) {
    final candidates = (cell['candidates'] as List?) ?? const [];
    final ink = (cell['ink'] as num?)?.toDouble();
    final evidence = cell['evidence'] as String?;
    final empty = candidates.isEmpty &&
        (evidence == null ? ink != null && ink < .03 : evidence == 'empty');
    return CellOutcome(empty ? '' : cell['display'] as String,
      review: cell['review'] as bool, read: candidates.isNotEmpty, empty: empty);
  }
}

/// Acceptance metrics from docs/ACEITACAO-PILOTO.md. Test-only: ground
/// truth never reaches production code.
class ReferenceScore {
  int filled = 0;
  int empty = 0;
  int correct = 0; // Exact visible notation.
  int numericOnly = 0; // Numerically equal, notation differs (unit or sign of zero).
  int wrongSign = 0; // Non-zero value with a missing or opposite sign.

  /// Sign fidelity, counted apart from numeric correctness: the visible
  /// sign of every filled cell shown, compared with the photograph.
  /// Zero is numerically equal whatever its sign (+00.00° = -00.00°), but
  /// a different or missing sign on a zero is still a fidelity failure.
  /// The equivalence never applies to non-zero values.
  int signExact = 0;
  int signOmitted = 0;
  int signOpposite = 0;
  int zeroSignOmitted = 0;
  int zeroSignOpposite = 0;
  int wrongValue = 0;
  int conflicts = 0;
  int unread = 0; // Filled at source, nothing presented.
  int invented = 0; // Value presented where the source is empty.
  int emptyProven = 0; // Empty at source and measured empty.
  int flaggedCorrect = 0; // Correct notation but still marked doubtful.

  /// Wrong values shown without any warning: the critical failure.
  int silentErrors = 0;

  /// Filled cells shown exactly and without a warning.
  int get clean => correct - flaggedCorrect;

  final List<String> details = [];

  @override
  String toString() => 'preenchidas $filled: corretas $correct '
      '(sem aviso $clean), só numéricas $numericOnly, sinal errado $wrongSign, '
      'valor errado $wrongValue, conflitos $conflicts, não lidas $unread, '
      'erros silenciosos $silentErrors | vazias $empty: inventadas $invented, '
      'vazio comprovado $emptyProven | sinal: fiel $signExact, omitido $signOmitted, '
      'oposto $signOpposite, zero sem sinal $zeroSignOmitted, zero com sinal oposto $zeroSignOpposite';
}

String _numeric(String v) => v.replaceAll('°', '').replaceAll(',', '.');

String _signOf(String v) => v.startsWith('-') ? '-' : v.startsWith('+') ? '+' : '';

bool _zeroValue(String v) =>
    RegExp(r'^[+-]?[0-9]{1,3}[.,][0-9]{2}°?$').hasMatch(v) && !RegExp('[1-9]').hasMatch(v);

ReferenceScore scoreOutcomes(Map<String, CellOutcome> outcomes, List<TruthCell> truth,
    {bool Function(TruthCell)? include}) {
  final score = ReferenceScore();
  for (final t in truth.where(include ?? (_) => true)) {
    final cell = outcomes[t.key];
    if (cell == null) throw StateError('Sem resultado para ${t.key}');
    final expected = t.value;
    if (expected == null) {
      score.empty++;
      if (cell.read) {
        score.invented++;
        score.details.add('${t.key}: inventado ${cell.display}');
      } else if (cell.empty) {
        score.emptyProven++;
      }
      continue;
    }
    score.filled++;
    if (!cell.read) {
      score.unread++;
      score.details.add('${t.key}: não lido (esperado $expected)');
      continue;
    }
    if (cell.conflict) {
      score.conflicts++;
      score.details.add('${t.key}: conflito (esperado $expected)');
      continue;
    }
    final shown = cell.display;
    final shownSign = _signOf(shown);
    final expectedSign = _signOf(expected);
    final zero = _zeroValue(shown) && _zeroValue(expected);
    if (shownSign == expectedSign) {
      score.signExact++;
    } else if (shownSign.isEmpty) {
      zero ? score.zeroSignOmitted++ : score.signOmitted++;
    } else {
      zero ? score.zeroSignOpposite++ : score.signOpposite++;
    }
    if (shown == expected) {
      score.correct++;
      if (cell.review) score.flaggedCorrect++;
    } else if (_numeric(shown) == _numeric(expected) ||
        (_zeroValue(shown) && _zeroValue(expected))) {
      // Numerically equal: unit notation, or the sign of a zero.
      score.numericOnly++;
      score.details.add('${t.key}: ${zero && shownSign != expectedSign
          ? 'sinal do zero' : 'notação'} $shown (esperado $expected)'
          '${cell.review ? '' : ' sem aviso'}');
    } else if (_numeric(shown).replaceAll(RegExp('[+-]'), '') ==
        _numeric(expected).replaceAll(RegExp('[+-]'), '')) {
      score.wrongSign++;
      if (!cell.review) score.silentErrors++;
      score.details.add('${t.key}: sinal ${shownSign.isEmpty ? 'omitido' : 'oposto'} '
        '$shown (esperado $expected)${cell.review ? ' com aviso' : ' SEM AVISO'}');
    } else {
      score.wrongValue++;
      if (!cell.review) score.silentErrors++;
      score.details.add('${t.key}: valor $shown (esperado $expected)'
        '${cell.review ? '' : ' SEM AVISO'}');
    }
  }
  return score;
}

Map<String, CellOutcome> outcomesOf(List<ReferenceRow> rows) => {
  for (final row in rows)
    for (final column in ReferenceDraftStore.columns(row))
      '${row.axle}|${row.label}|$column': CellOutcome.of(row.cells[column], column),
};

ReferenceScore scoreReference(List<ReferenceRow> rows, List<TruthCell> truth,
        {bool Function(TruthCell)? include}) =>
    scoreOutcomes(outcomesOf(rows), truth, include: include);

/// Truth for every applicable position of [layout], from values keyed by
/// `axle|label` with five entries (global, left, right, tol −, tol +).
List<TruthCell> referencePhotoTruth(List<ReferenceRow> layout,
    Map<String, List<String?>> values) => [
  for (final row in layout)
    for (final column in ReferenceDraftStore.columns(row))
      TruthCell(row.axle, row.label, column, values['${row.axle}|${row.label}']![column]),
];
