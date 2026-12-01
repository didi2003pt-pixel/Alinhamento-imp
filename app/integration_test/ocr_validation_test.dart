import 'dart:convert';
import 'dart:io';
import 'package:alignment_center/ocr.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import '../test/support/reference_scoring.dart';

/// Real ML Kit on an Android device or emulator. Runs only in the private
/// validation environment, which adds its photographs as assets under
/// `validation/CASE/` (photo.* and truth.json). The public repository never
/// contains photographs or diagnostics; without assets the test does nothing.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('real ML Kit reading of the validation photographs', (tester) async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final assets = manifest.listAssets().where((a) => a.startsWith('validation/')).toList();
    final cases = {for (final a in assets) a.split('/')[1]}.toList()..sort();
    final report = <String, Object?>{};
    final temp = await Directory.systemTemp.createTemp('validation-');
    try {
      for (final name in cases) {
        final photoAsset = assets.firstWhere((a) => a.startsWith('validation/$name/photo.'));
        final photo = File('${temp.path}/$name-${photoAsset.split('/').last}');
        await photo.writeAsBytes((await rootBundle.load(photoAsset)).buffer.asUint8List());
        final values = {
          for (final e in (jsonDecode(await rootBundle.loadString('validation/$name/truth.json')) as Map).entries)
            e.key as String: (e.value as List).cast<String?>(),
        };
        final result = await tester.runAsync(() => OnDeviceOcr().read(photo));
        if (result == null) throw StateError('$name: leitura sem resultado');
        final rows = result.referenceRows;
        final truth = referencePhotoTruth(rows, values);
        final score = scoreReference(rows, truth);
        bool priority(TruthCell t) => t.axle == 'Dianteiro' &&
            const {'Convergência total', 'Semi-convergência', 'Cambagem', 'Ângulo de avanço'}
                .contains(t.label);
        report[name] = {
          'score': score.toString(),
          'priority': scoreReference(rows, truth, include: priority).toString(),
          'rear': scoreReference(rows, truth, include: (t) => t.axle == 'Traseiro').toString(),
          'details': score.details,
          'silentErrors': score.silentErrors,
          'invented': score.invented,
          'trace': result.trace?.toJson(rows: rows),
        };
      }
    } finally {
      await temp.delete(recursive: true);
    }
    binding.reportData = {'cases': report};
  });
}
