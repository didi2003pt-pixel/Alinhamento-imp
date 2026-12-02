import 'dart:io';
import 'package:alignment_center/corghi_reference.dart';
import 'package:alignment_center/ocr.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> pumpReading(WidgetTester tester, OcrResult result) async {
  await tester.binding.setSurfaceSize(const Size(800, 1400));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(MaterialApp(home: OcrReviewPage(
    photo: File('missing-test-photo.jpg'), readText: (_) async => result,
    loadDrafts: (_, _) async => const {})));
  await tester.pumpAndSettle();
}

void main() {
  const row = ReferenceRow('Traseiro', 'Cambagem', false, [
    ReferenceCell([]), ReferenceCell(['-01.75°']), ReferenceCell(['01.75']),
    ReferenceCell([]), ReferenceCell([]),
  ]);

  testWidgets('reading shows the printed values and one action, no technical counts', (tester) async {
    await pumpReading(tester, const OcrResult('Resumo dos dados do banco', referenceRows: [row]));
    expect(find.text('Valores de referência'), findsOneWidget);
    expect(find.text('Cambagem'), findsOneWidget);
    expect(find.text('-01.75°'), findsOneWidget);
    expect(find.text('01.75 *'), findsOneWidget);
    expect(find.textContaining('saem assinalados no relatório'), findsOneWidget);
    final action = find.byKey(const Key('generate-reference-pdf'));
    expect(tester.widget<FilledButton>(action).onPressed, isNotNull);
    expect(find.text('Gerar relatório'), findsOneWidget);
    // The client sheet never carries the photograph: no attach option.
    expect(find.byKey(const Key('attach-photo')), findsNothing);
    expect(find.byType(SwitchListTile), findsNothing);
    expect(find.textContaining('campos sem avisos'), findsNothing);
    // Correction is a menu action, not on the main screen (the notice only names it).
    expect(find.text('Corrigir valores'), findsNothing);
    await tester.tap(find.byKey(const Key('reading-menu')));
    await tester.pumpAndSettle();
    expect(find.text('Corrigir valores'), findsOneWidget);
    // The photo document stays available, outside the normal flow.
    expect(find.text('Documento com a fotografia do ecrã'), findsOneWidget);
    expect(find.text('Diagnóstico técnico'), findsOneWidget);
    await tester.tap(find.text('Diagnóstico técnico'));
    await tester.pumpAndSettle();
    expect(find.textContaining('campos sem avisos'), findsOneWidget);
  });

  testWidgets('an unread screen offers a document with the photograph', (tester) async {
    await pumpReading(tester, const OcrResult('Antes e depois'));
    expect(find.text('Ecrã ainda não lido automaticamente'), findsOneWidget);
    expect(find.text('Gerar relatório'), findsNothing);
    final action = find.byKey(const Key('generate-photo-pdf'));
    expect(tester.widget<FilledButton>(action).onPressed, isNotNull);
  });

  testWidgets('a photograph without text cannot produce a document', (tester) async {
    await pumpReading(tester, const OcrResult(''));
    expect(find.text('Não foi detetado texto'), findsOneWidget);
    final action = find.byKey(const Key('generate-photo-pdf'));
    expect(tester.widget<FilledButton>(action).onPressed, isNull);
  });
}
