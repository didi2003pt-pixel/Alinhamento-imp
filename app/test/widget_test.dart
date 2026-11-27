import 'dart:io';
import 'package:alignment_center/main.dart';
import 'package:alignment_center/capture.dart';
import 'package:image_picker/image_picker.dart';
import 'package:alignment_center/storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeCaptureService implements CaptureService {
  @override
  Future<XFile?> pick(ImageSource source) async => null;
  @override
  Future<XFile?> recover() async => null;
  @override
  Future<List<File>> listSaved() async => [];
  @override
  Future<File> save(XFile image) async => throw UnimplementedError();
  @override
  Future<void> remove(File image) async {}
}

void main() {
  Future<StorageStatus> ready() async =>
      const StorageStatus(today: 0, total: 0, documentBytes: 0);

  testWidgets('Home opens capture and returns to home', (tester) async {
    await tester.pumpWidget(AlignmentApp(loadStorage: ready, captureService: FakeCaptureService()));
    await tester.pumpAndSettle();
    expect(find.text('Área de trabalho'), findsOneWidget);
    expect(find.text('Ainda não existem relatórios'), findsOneWidget);
    await tester.tap(find.byKey(const Key('new-report')));
    await tester.pumpAndSettle();
    expect(find.text('Fotografar alinhamento'), findsOneWidget);
    await tester.tap(find.text('Importar da galeria'));
    await tester.pumpAndSettle();
    expect(find.text('Ainda não existem fotografias guardadas.'), findsOneWidget);
    await tester.ensureVisible(find.text('Voltar ao início'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Voltar ao início'));
    await tester.pumpAndSettle();
    expect(find.text('Área de trabalho'), findsOneWidget);
  });

  testWidgets('Documents and settings are accessible', (tester) async {
    await tester.pumpWidget(AlignmentApp(loadStorage: ready, captureService: FakeCaptureService()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Documentos'));
    await tester.pumpAndSettle();
    expect(find.text('Biblioteca de documentos'), findsOneWidget);
    await tester.tap(find.text('Definições'));
    await tester.pumpAndSettle();
    expect(find.text('Privacidade'), findsOneWidget);
  });

  testWidgets('Storage failure is shown and can be retried', (tester) async {
    var attempts = 0;
    await tester.pumpWidget(AlignmentApp(loadStorage: () async {
      if (++attempts == 1) throw StateError('test');
      return ready();
    }));
    await tester.pumpAndSettle();
    expect(find.text('Não foi possível abrir o armazenamento local.'), findsOneWidget);
    await tester.ensureVisible(find.text('Tentar novamente').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tentar novamente').first);
    await tester.pumpAndSettle();
    expect(find.text('Ainda não existem relatórios'), findsOneWidget);
  });

  test('Format bytes', () {
    expect(formatBytes(0), '0 B');
    expect(formatBytes(1024), '1.0 KB');
  });
}
