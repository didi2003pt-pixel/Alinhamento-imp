import 'corghi_reference.dart';
import 'reference_draft_store.dart';

/// Counts OCR warnings, not verified accuracy against the source photograph.
class ReferenceReadCounts {
  const ReferenceReadCounts(this.clear, this.uncertain, this.missing);
  final int clear;
  final int uncertain;
  final int missing;
  int get total => clear + uncertain + missing;

  factory ReferenceReadCounts.fromRows(Iterable<ReferenceRow> rows) {
    var clear = 0;
    var uncertain = 0;
    var missing = 0;
    for (final row in rows) {
      for (final column in ReferenceDraftStore.columns(row)) {
        final cell = row.cells[column];
        if (cell.candidates.isEmpty) {
          missing++;
        } else if (cell.needsReview(column)) {
          uncertain++;
        } else {
          clear++;
        }
      }
    }
    return ReferenceReadCounts(clear, uncertain, missing);
  }
}
