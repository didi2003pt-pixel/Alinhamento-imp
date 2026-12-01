import 'corghi_reference.dart';
import 'reference_draft_store.dart';

/// Counts OCR warnings, not verified accuracy against the source photograph.
/// Empty cells are proven empty by ink measurement; unread cells either
/// contain text that was not recognised or could not be measured.
class ReferenceReadCounts {
  const ReferenceReadCounts(this.clear, this.uncertain, this.unread, [this.empty = 0]);
  final int clear;
  final int uncertain;
  final int unread;
  final int empty;

  /// Unread plus empty, as reported before ink measurement existed.
  int get missing => unread + empty;
  int get total => clear + uncertain + unread + empty;

  /// Positions where the photograph shows, or may show, a value.
  int get applicable => total - empty;

  factory ReferenceReadCounts.fromRows(Iterable<ReferenceRow> rows) {
    var clear = 0;
    var uncertain = 0;
    var unread = 0;
    var empty = 0;
    for (final row in rows) {
      for (final column in ReferenceDraftStore.columns(row)) {
        final cell = row.cells[column];
        if (cell.emptyAtSource) {
          empty++;
        } else if (cell.candidates.isEmpty) {
          unread++;
        } else if (cell.needsReview(column)) {
          uncertain++;
        } else {
          clear++;
        }
      }
    }
    return ReferenceReadCounts(clear, uncertain, unread, empty);
  }
}
