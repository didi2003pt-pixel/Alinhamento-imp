import 'dart:convert';
import 'dart:io';
import 'package:alignment_center/corghi_reference.dart';
import 'package:alignment_center/ocr_trace.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/photo_cell_evidence.dart';
import 'support/reference_scoring.dart';

/// Regression against real device reads that are kept OUTSIDE the public
/// repository (photographs and diagnostics are private).
///
/// MULTIPNEUS_VALIDATION_DIR points to a directory with one sub-directory
/// per case:
/// - trace.json: «Exportar diagnóstico da leitura» from the phone;
/// - truth.json: independent visual transcription,
///   {"Dianteiro|Cambagem": [global, left, right, tol-, tol+]}, null = empty;
/// - photo.jpg (optional, same SHA-256 as the trace): ink and reflection are
///   measured again with the current code (hybrid replay).
///
/// The device result inside each trace is the per-cell baseline. A cell that
/// the device showed exactly and without warning must stay so; the 15 front
/// priority cells must match the transcription; no metric may get worse.
final _dir = Platform.environment['MULTIPNEUS_VALIDATION_DIR'];

void main() {
  test('real device traces: per-cell regression and acceptance metrics', () async {
    final cases = Directory(_dir!).listSync().whereType<Directory>().toList()
      ..sort((a, b) => a.path.compareTo(b.path));
    expect(cases, isNotEmpty);
    for (final folder in cases) {
      final name = folder.uri.pathSegments.where((s) => s.isNotEmpty).last;
      final json = (jsonDecode(File('${folder.path}/trace.json').readAsStringSync()) as Map)
          .cast<String, Object?>();
      final trace = OcrTrace.fromJson(json);
      final values = {
        for (final e in (jsonDecode(File('${folder.path}/truth.json').readAsStringSync()) as Map).entries)
          e.key as String: (e.value as List).cast<String?>(),
      };
      final baseline = <String, CellOutcome>{
        for (final row in json['result'] as List)
          for (final cell in (row as Map)['cells'] as List)
            '${row['axle']}|${row['label']}|${(cell as Map)['column']}':
              CellOutcome.fromTrace(cell.cast<String, Object?>()),
      };

      final recorded = await replayTrace(trace);
      final photos = folder.listSync().whereType<File>()
          .where((f) => f.uri.pathSegments.last.startsWith('photo.')).toList();
      var current = recorded;
      var mode = 'registo';
      final recordedScore = scoreOutcomes(outcomesOf(recorded.rows),
        referencePhotoTruth(recorded.rows, values));
      // ignore: avoid_print
      print('\n== $name · só registo (tinta gravada no telemóvel): $recordedScore');
      if (photos.isNotEmpty &&
          sha256.convert(photos.single.readAsBytesSync()).toString() == trace.sourceSha256) {
        final scratch = await Directory.systemTemp.createTemp('hybrid-replay-');
        try {
          current = await interpretReferencePages(trace.original!, trace.blue,
            PhotoCellEvidence(trace, photos.single, scratch));
          mode = 'híbrido (tinta medida na fotografia)';
        } finally {
          await scratch.delete(recursive: true);
        }
      }
      final truth = referencePhotoTruth(current.rows, values);
      final now = outcomesOf(current.rows);
      bool priority(TruthCell t) =>
          t.axle == 'Dianteiro' && frontPriorityLabels.contains(t.label);
      final report = StringBuffer('\n== $name · modo $mode\n');
      for (final (title, filter) in [
        ('todas', null), ('prioritárias', priority),
        ('dianteiro', (TruthCell t) => t.axle == 'Dianteiro'),
        ('traseiro', (TruthCell t) => t.axle == 'Traseiro'),
      ]) {
        report
          ..writeln('antes  $title: ${scoreOutcomes(baseline, truth, include: filter)}')
          ..writeln('depois $title: ${scoreOutcomes(now, truth, include: filter)}');
      }
      for (final t in truth) {
        final a = baseline[t.key]!;
        final b = now[t.key]!;
        if (a.display != b.display || a.review != b.review || a.empty != b.empty) {
          String show(CellOutcome o) =>
              o.empty ? 'VAZIO' : '${o.read ? o.display : '—'}${o.review ? ' *' : ''}';
          report.writeln('  ${t.key}: ${show(a)} → ${show(b)} (fonte ${t.value ?? 'vazia'})');
        }
      }
      report.writeln('  ${current.diagnostics['Células'] ?? ''}');
      report.writeln('  ${current.diagnostics['Unidade'] ?? ''}');
      // ignore: avoid_print
      print(report);

      final before = scoreOutcomes(baseline, truth);
      final after = scoreOutcomes(now, truth);
      expect(after.silentErrors, 0, reason: '$name: ${after.details}');
      expect(after.invented, 0, reason: '$name: ${after.details}');
      for (final t in truth) {
        final a = baseline[t.key]!;
        if (t.value != null && a.display == t.value && !a.review) {
          expect((now[t.key]!.display, now[t.key]!.review), (t.value, false),
            reason: '$name: ${t.key} era exato e sem aviso');
        }
      }
      for (final t in truth.where((t) => priority(t) && t.value != null)) {
        expect(now[t.key]!.display, t.value, reason: '$name: prioritária ${t.key}');
      }
      expect(after.correct, greaterThanOrEqualTo(before.correct), reason: name);
      expect(after.clean, greaterThanOrEqualTo(before.clean), reason: name);
      expect(after.unread, lessThanOrEqualTo(before.unread), reason: name);
      expect(after.wrongSign + after.wrongValue + after.conflicts,
        lessThanOrEqualTo(before.wrongSign + before.wrongValue + before.conflicts), reason: name);
      expect(after.emptyProven, greaterThanOrEqualTo(before.emptyProven), reason: name);
    }
  }, skip: _dir == null
      ? 'MULTIPNEUS_VALIDATION_DIR não definido: os dados reais ficam fora do repositório público.'
      : false);
}
