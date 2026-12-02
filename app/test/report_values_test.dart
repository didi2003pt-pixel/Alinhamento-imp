import 'package:alignment_center/corghi_reference.dart';
import 'package:alignment_center/reference_draft_store.dart';
import 'package:alignment_center/report_values.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('each cell has one presentation; doubt is marked, never hidden', () {
    const row = ReferenceRow('Dianteiro', 'Cambagem', false, [
      ReferenceCell([]), ReferenceCell(['+00.00°']), ReferenceCell(['01.75°']),
      ReferenceCell([], ink: .3), ReferenceCell(['+01.00°', '-01.00°']),
    ]);
    final line = ReportContent.fromRows(const [row]).sections.single.lines.single;
    expect(line.global, isFalse);
    expect(line.left.kind, ValueKind.value);
    expect(line.right.kind, ValueKind.uncertain);
    expect(line.right.toString(), '01.75° *');
    expect(line.toleranceMinus.kind, ValueKind.unread);
    expect(line.tolerancePlus.toString(), 'Por verificar *');
  });

  test('a total uses one value; non-applicable positions are blank, not N/A', () {
    const row = ReferenceRow('Traseiro', 'Convergência total', true, [
      ReferenceCell(['+00.32°']), ReferenceCell([]), ReferenceCell([]),
      ReferenceCell(['-00.32°']), ReferenceCell(['+00.32°']),
    ]);
    final content = ReportContent.fromRows(const [row]);
    final line = content.sections.single.lines.single;
    expect(line.global, isTrue);
    expect(line.single.toString(), '+00.32°');
    expect(line.left.kind, ValueKind.blank);
    expect(content.needsCheck, isFalse);
    expect(content.hasUnread, isFalse);
  });

  test('rows proven empty are omitted unless corrected; corrections win', () {
    const empty = ReferenceRow('Dianteiro', 'Ângulo incluso', false, [
      ReferenceCell([]), ReferenceCell([], ink: 0), ReferenceCell([], ink: 0),
      ReferenceCell([], ink: 0), ReferenceCell([], ink: 0),
    ]);
    expect(ReportContent.fromRows(const [empty]).sections, isEmpty);
    final key = ReferenceDraftStore.key(empty, 1);
    final corrected = ReportContent.fromRows(const [empty], {key: '+00.50°'});
    expect(corrected.sections.single.lines.single.left.toString(), '+00.50°');
    final absent = ReportContent.fromRows(const [empty], {key: null});
    expect(absent.sections.single.lines.single.left.kind, ValueKind.empty);
  });
}
