import 'package:alignment_center/corghi_reference.dart';
import 'package:alignment_center/reference_read_counts.dart';
import 'package:alignment_center/reference_pdf.dart';
import 'package:flutter_test/flutter_test.dart';

import 'corghi_sample_regression_test.dart' as fixture;
import 'support/pdf_content.dart';

void main() {
  test('counts each axle separately without counting non-applicable cells', () {
    final rows = parseCorghiReference(fixture.lines, fixture.headers, fixture.sampleWords());
    final front = ReferenceReadCounts.fromRows(rows.where((r) => r.axle == 'Dianteiro'));
    final rear = ReferenceReadCounts.fromRows(rows.where((r) => r.axle == 'Traseiro'));
    final priority = ReferenceReadCounts.fromRows(rows.where((r) =>
      r.axle == 'Dianteiro' && frontPriorityLabels.contains(r.label)));
    expect(front.total, 35);
    expect(front.clear, 28);
    expect(front.missing, 7);
    expect(rear.total, 17);
    expect(rear.clear, 14);
    expect(rear.missing, 3);
    expect(priority.total, 15);
    expect(priority.clear, 15);
  });

  test('counts opposite tolerance signs as warnings consistently with PDF', () async {
    const row = ReferenceRow('Dianteiro', 'Cambagem', false, [
      ReferenceCell([]), ReferenceCell(['+00.00°']), ReferenceCell(['-01.75°']),
      ReferenceCell(['+01.00°']), ReferenceCell(['-01.00°']),
    ]);
    final counts = ReferenceReadCounts.fromRows([row]);
    expect(counts.clear, 2);
    expect(counts.uncertain, 2);
    expect(counts.missing, 0);
    final pdf = await ReferencePdf.preview(
      rows: [row], reviewed: {}, date: DateTime(2026, 11, 27));
    expect(pdfPageText(pdf).single,
      contains('Cambagem +00.00° -01.75° Por verificar * Por verificar *'));
    expect(const ReferenceCell(['+00.00°']).hasOppositeToleranceSign(3), isFalse);
  });
}
