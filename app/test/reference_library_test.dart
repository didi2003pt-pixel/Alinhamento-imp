import 'dart:io';
import 'package:alignment_center/reference_library.dart';
import 'package:alignment_center/vehicle_identity.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('test archive lists stored PDFs and filters by date', (tester) async {
    await tester.pumpWidget(MaterialApp(home: ReferenceLibraryPage(
      load: () async => [
        ArchivedReference(File('first.pdf'), DateTime(2026, 11, 27, 18), 1024, identity: const VehicleIdentity(plate: 'AA-00-BB', vehicle: 'Teste')),
        ArchivedReference(File('second.pdf'), DateTime(2026, 11, 26, 17), 2048),
      ],
    )));
    await tester.pumpAndSettle();
    expect(find.text('2 de 2 PDFs de teste'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '27/11/2026');
    await tester.pumpAndSettle();
    expect(find.text('1 de 2 PDFs de teste'), findsOneWidget);
    expect(find.textContaining('26/11/2026 17:00:00'), findsNothing);
    expect(find.textContaining('27/11/2026 18:00:00'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'aa00bb');
    await tester.pumpAndSettle();
    expect(find.text('1 de 2 PDFs de teste'), findsOneWidget);
    expect(find.text('AA-00-BB · Teste'), findsOneWidget);
  });

  testWidgets('empty test archive has a clear message', (tester) async {
    await tester.pumpWidget(MaterialApp(home: ReferenceLibraryPage(load: () async => [])));
    await tester.pumpAndSettle();
    expect(find.text('Ainda não existem PDFs de teste guardados.'), findsOneWidget);
  });
}
