import 'dart:io';
import 'package:alignment_center/corghi_reference.dart';
import 'package:alignment_center/ocr.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const row = ReferenceRow('Traseiro', 'Cambagem', false, [
    ReferenceCell([]), ReferenceCell(['-01.75°']), ReferenceCell(['-01.75°']),
    ReferenceCell([]), ReferenceCell([]),
  ]);

  testWidgets('automatic reference PDF is enabled without opening optional review', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      home: OcrReviewPage(
        photo: File('missing-test-photo.jpg'),
        readText: (_) async => const OcrResult(
          'Resumo dos dados do banco', referenceRows: [row]),
      ),
    ));
    await tester.pumpAndSettle();
    final action = find.widgetWithText(FilledButton, 'Gerar PDF de referências');
    expect(action, findsOneWidget);
    expect(tester.widget<FilledButton>(action).onPressed, isNotNull);
    expect(find.text('Corrigir valores (opcional)'), findsOneWidget);
    expect(find.text('2 campos sem avisos de leitura'), findsOneWidget);
    expect(find.text('Cambagem'), findsNothing);
    await tester.tap(find.text('Ver valores reconhecidos'));
    await tester.pumpAndSettle();
    expect(find.text('Cambagem'), findsOneWidget);
  });

  testWidgets('unknown screen is not offered a reference PDF', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      home: OcrReviewPage(
        photo: File('missing-test-photo.jpg'),
        readText: (_) async => const OcrResult('Antes e depois'),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Gerar PDF de referências'), findsNothing);
    expect(find.text('Tipo de ecrã não confirmado'), findsOneWidget);
  });
}
