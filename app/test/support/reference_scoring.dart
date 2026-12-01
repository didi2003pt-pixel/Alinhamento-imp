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
}

/// Acceptance metrics from docs/ACEITACAO-PILOTO.md. Test-only: ground
/// truth never reaches production code.
class ReferenceScore {
  int filled = 0;
  int empty = 0;
  int correct = 0; // Exact visible notation.
  int numericOnly = 0; // Same magnitude and sign, notation differs (unit).
  int wrongSign = 0;
  int wrongValue = 0;
  int conflicts = 0;
  int unread = 0; // Filled at source, nothing presented.
  int invented = 0; // Value presented where the source is empty.
  int emptyProven = 0; // Empty at source and measured empty.
  int flaggedCorrect = 0; // Correct notation but still marked doubtful.

  /// Wrong values shown without any warning: the critical failure.
  int silentErrors = 0;

  final List<String> details = [];

  @override
  String toString() => 'preenchidas $filled: corretas $correct '
      '(com aviso $flaggedCorrect), só numéricas $numericOnly, sinal errado $wrongSign, '
      'valor errado $wrongValue, conflitos $conflicts, não lidas $unread, '
      'erros silenciosos $silentErrors | vazias $empty: inventadas $invented, '
      'vazio comprovado $emptyProven';
}

String _numeric(String v) => v.replaceAll('°', '').replaceAll(',', '.');

ReferenceScore scoreReference(List<ReferenceRow> rows, List<TruthCell> truth,
    {bool Function(TruthCell)? include}) {
  final score = ReferenceScore();
  for (final t in truth.where(include ?? (_) => true)) {
    final row = rows.singleWhere((r) => r.axle == t.axle && r.label == t.label);
    final cell = row.cells[t.column];
    final where = '${t.axle}/${t.label}/${t.column}';
    final expected = t.value;
    if (expected == null) {
      score.empty++;
      if (cell.candidates.isNotEmpty) {
        score.invented++;
        score.details.add('$where: inventado ${cell.candidates}');
      } else if (cell.emptyAtSource) {
        score.emptyProven++;
      }
      continue;
    }
    score.filled++;
    if (cell.candidates.isEmpty) {
      score.unread++;
      score.details.add('$where: não lido (esperado $expected)');
      continue;
    }
    if (cell.conflict) {
      score.conflicts++;
      score.details.add('$where: conflito ${cell.candidates} (esperado $expected)');
      continue;
    }
    final shown = cell.display;
    final flagged = cell.needsReview(t.column);
    if (shown == expected) {
      score.correct++;
      if (flagged) score.flaggedCorrect++;
    } else if (_numeric(shown) == _numeric(expected)) {
      score.numericOnly++;
      score.details.add('$where: notação $shown (esperado $expected)');
    } else if (_numeric(shown).replaceAll(RegExp('[+-]'), '') ==
        _numeric(expected).replaceAll(RegExp('[+-]'), '')) {
      score.wrongSign++;
      if (!flagged) score.silentErrors++;
      score.details.add('$where: sinal $shown (esperado $expected)${flagged ? '' : ' SEM AVISO'}');
    } else {
      score.wrongValue++;
      if (!flagged) score.silentErrors++;
      score.details.add('$where: valor $shown (esperado $expected)${flagged ? '' : ' SEM AVISO'}');
    }
  }
  return score;
}

/// Transcription of the reference photograph supplied by the workshop
/// («Resumo dos dados do banco»), confirmed visually. Test data only.
List<TruthCell> referencePhotoTruth(List<ReferenceRow> layout,
    Map<String, List<String?>> values) => [
  for (final row in layout)
    for (final column in ReferenceDraftStore.columns(row))
      TruthCell(row.axle, row.label, column, values['${row.axle}|${row.label}']![column]),
];
