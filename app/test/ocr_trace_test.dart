import 'dart:convert';
import 'dart:io';
import 'package:alignment_center/app_info.dart';
import 'package:alignment_center/corghi_reference.dart';
import 'package:alignment_center/ocr_trace.dart';
import 'package:flutter_test/flutter_test.dart';

import 'corghi_sample_regression_test.dart' as fixture;
import 'support/reference_scoring.dart';

OcrLine single(OcrBox b) {
  final item = OcrItem(b.text, b.x, b.y, b.width, b.height, confidence: .9);
  return OcrLine(item, [item]);
}

/// The simulated sample as one engine page (labels, headers and values as
/// separate lines). Coordinates are illustrative, not real ML Kit output.
OcrPage samplePage({List<OcrBox>? words}) => OcrPage('sample', [
  for (final b in fixture.lines) single(b),
  for (final b in fixture.headers) single(b),
  for (final b in words ?? fixture.sampleWords()) single(b),
]);

Map<String, List<String?>> sampleTruth() => {
  for (final row in fixture.sample) '${row.axle}|${row.label}': row.cells,
};

void main() {
  test('app version constant matches pubspec', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, contains('version: $appVersion+$appBuild'));
  });

  test('interpretation of a page matches the direct parser', () async {
    final outcome = await interpretReferencePages(samplePage(), null, null);
    final direct = parseCorghiReference(fixture.lines, fixture.headers, fixture.sampleWords());
    for (var i = 0; i < direct.length; i++) {
      for (var c = 0; c < 5; c++) {
        expect(outcome.rows[i].cells[c].display, direct[i].cells[c].display);
      }
    }
    final score = scoreReference(outcome.rows,
      referencePhotoTruth(outcome.rows, sampleTruth()));
    expect(score.filled, 42);
    expect(score.empty, 10);
    expect(score.correct, 42);
    expect(score.invented, 0);
    expect(score.silentErrors, 0);
  });

  test('trace survives JSON and replays recorded ink and crops by cell', () async {
    final words = fixture.sampleWords()
      ..removeWhere((b) => b.y == 431 && b.x == 412)
      ..add(const OcrBox('06.20°', 412, 431, 55, 14));
    final trace = OcrTrace(app: '$appVersion+$appBuild', createdAt: DateTime.utc(2026, 12, 1),
      original: samplePage(words: words), sourceWidth: 4000, sourceHeight: 3000,
      width: 2400, height: 1800, nativeCrops: true);
    trace.ink['Dianteiro|Ângulo incluso|1'] = 0;
    trace.ink['Dianteiro|Ângulo de avanço|1'] = .31;
    trace.timings['total'] = 1234;
    const crop = FrontReadTarget('Ângulo de avanço', 1, 412, 431, 60, 16);
    trace.crops
      ..add(const CropRead(OcrPass.blueCrop, crop, '+06.20°'))
      ..add(const CropRead(OcrPass.originalCrop, crop, '+06.20°'));

    final decoded = OcrTrace.fromJson(
      (jsonDecode(jsonEncode(trace.toJson())) as Map).cast<String, Object?>());
    expect(decoded.ink['Dianteiro|Ângulo incluso|1'], 0);
    expect(decoded.crops, hasLength(2));
    expect(decoded.timings['total'], 1234);
    expect(decoded.original!.lines.first.elements.single.confidence, .9);

    final outcome = await replayTrace(decoded);
    final caster = outcome.rows.singleWhere((r) =>
      r.axle == 'Dianteiro' && r.label == 'Ângulo de avanço').cells[1];
    // The sign was read by two independent crop passes.
    expect(caster.display, '+06.20°');
    expect(caster.needsSignReview, isFalse);
    expect(caster.readings.map((r) => r.pass),
      containsAll([OcrPass.original, OcrPass.blueCrop, OcrPass.originalCrop]));
    final included = outcome.rows.singleWhere((r) =>
      r.axle == 'Dianteiro' && r.label == 'Ângulo incluso').cells[1];
    expect(included.emptyAtSource, isTrue);
    expect(outcome.diagnostics['Células'], contains('vazias na origem'));
  });

  test('the exported trace includes the interpreted result and no image', () async {
    final trace = OcrTrace(app: 'test', createdAt: DateTime.utc(2026, 12, 1),
      original: samplePage());
    final outcome = await replayTrace(trace);
    final json = trace.toJson(rows: outcome.rows);
    expect(json['format'], 'multipneus-ocr-trace');
    expect((json['result'] as List), hasLength(15));
    expect(jsonEncode(json), isNot(contains('base64')));
  });

  test('incompatible traces are rejected', () {
    expect(() => OcrTrace.fromJson({'format': 'other', 'schema': 1}),
      throwsFormatException);
  });
}
