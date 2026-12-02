import 'corghi_reference.dart';
import 'reference_draft_store.dart';

/// How one value is presented to the operator and on the printed report.
enum ValueKind {
  /// Read without doubt, or confirmed manually.
  value,

  /// Read, but a sign, unit, format or position is in doubt: shown with a
  /// mark so it is checked against the photograph. Never hidden.
  uncertain,

  /// Text is (or may be) present in the photograph but was not read.
  unread,

  /// Proven empty in the photograph, or marked absent manually.
  empty,

  /// The parameter has no value in this position (e.g. left/right of a
  /// total). Printed blank, never as "N/A".
  blank,
}

class ReportValue {
  const ReportValue(this.kind, [this.text = '']);
  final ValueKind kind;
  final String text;

  bool get needsCheck => kind == ValueKind.uncertain;

  @override
  String toString() => switch (kind) {
    ValueKind.value => text,
    ValueKind.uncertain => '$text *',
    ValueKind.unread => 'Não lido',
    ValueKind.empty => '—',
    ValueKind.blank => '',
  };
}

class ReportLine {
  const ReportLine(this.label, {required this.global, this.single = const ReportValue(ValueKind.blank),
      this.left = const ReportValue(ValueKind.blank), this.right = const ReportValue(ValueKind.blank),
      required this.toleranceMinus, required this.tolerancePlus});
  final String label;

  /// One value for the axle (total toe, steering, set-back, thrust angle).
  final bool global;
  final ReportValue single;
  final ReportValue left;
  final ReportValue right;
  final ReportValue toleranceMinus;
  final ReportValue tolerancePlus;

  List<ReportValue> get values => global
      ? [single, toleranceMinus, tolerancePlus]
      : [left, right, toleranceMinus, tolerancePlus];
}

class ReportSection {
  const ReportSection(this.axle, this.lines);
  final String axle;
  final List<ReportLine> lines;
}

/// The same content on screen and on paper. Manual corrections replace the
/// automatic reading; a row whose every position is proven empty in the
/// photograph is left out (the screen shows nothing for that parameter).
class ReportContent {
  const ReportContent(this.sections);
  final List<ReportSection> sections;

  bool get needsCheck =>
      sections.expand((s) => s.lines).expand((l) => l.values).any((v) => v.needsCheck);
  bool get hasUnread => sections.expand((s) => s.lines).expand((l) => l.values)
      .any((v) => v.kind == ValueKind.unread);

  factory ReportContent.fromRows(List<ReferenceRow> rows,
      [Map<String, String?> reviewed = const {}]) {
    ReportValue valueOf(ReferenceRow row, int column) {
      final key = ReferenceDraftStore.key(row, column);
      if (reviewed.containsKey(key)) {
        final manual = reviewed[key];
        return manual == null
            ? const ReportValue(ValueKind.empty)
            : ReportValue(ValueKind.value, manual);
      }
      final cell = row.cells[column];
      if (cell.candidates.isEmpty) {
        return cell.emptyAtSource
            ? const ReportValue(ValueKind.empty)
            : const ReportValue(ValueKind.unread);
      }
      // Not presented as a number: divergent readings, an invalid format, a
      // value where the photograph shows no text, or a sign that contradicts
      // its tolerance column. The photograph settles it.
      if (cell.conflict || cell.needsFormatReview || cell.inkContradiction ||
          cell.hasOppositeToleranceSign(column)) {
        return const ReportValue(ValueKind.uncertain, 'Por verificar');
      }
      return cell.needsReview(column)
          ? ReportValue(ValueKind.uncertain, cell.display)
          : ReportValue(ValueKind.value, cell.display);
    }

    final sections = <ReportSection>[];
    for (final axle in ['Dianteiro', 'Traseiro']) {
      final lines = <ReportLine>[];
      for (final row in rows.where((r) => r.axle == axle)) {
        final columns = ReferenceDraftStore.columns(row);
        final values = {for (final c in columns) c: valueOf(row, c)};
        if (values.values.every((v) => v.kind == ValueKind.empty) &&
            columns.every((c) => !reviewed.containsKey(ReferenceDraftStore.key(row, c)))) {
          continue;
        }
        lines.add(row.global
            ? ReportLine(row.label, global: true, single: values[0]!,
                toleranceMinus: values[3]!, tolerancePlus: values[4]!)
            : ReportLine(row.label, global: false, left: values[1]!, right: values[2]!,
                toleranceMinus: values[3]!, tolerancePlus: values[4]!));
      }
      if (lines.isNotEmpty) sections.add(ReportSection(axle, List.unmodifiable(lines)));
    }
    return ReportContent(List.unmodifiable(sections));
  }
}
