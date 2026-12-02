import 'dart:io';
import 'package:alignment_center/main.dart';
import 'package:alignment_center/capture.dart';
import 'package:alignment_center/workshop_profile.dart';
import 'package:image_picker/image_picker.dart';
import 'package:alignment_center/storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeCaptureService implements CaptureService {
  final picked = <ImageSource>[];
  @override
  Future<XFile?> pick(ImageSource source) async {
    picked.add(source);
    return null;
  }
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
  final workshop = WorkshopProfile(directory: () async => Directory.systemTemp.createTempSync('ws-'));

  Widget app({Future<StorageStatus> Function()? storage, FakeCaptureService? capture}) => AlignmentApp(
    loadStorage: storage ?? ready, captureService: capture ?? FakeCaptureService(),
    loadReports: () async => [], workshop: workshop);

  testWidgets('home is the new report: photograph or import', (tester) async {
    final capture = FakeCaptureService();
    await tester.pumpWidget(app(capture: capture));
    await tester.pumpAndSettle();
    expect(find.text('Novo relatório'), findsOneWidget);
    expect(find.text('Fotografar ecrã'), findsOneWidget);
    expect(find.text('Importar fotografia'), findsOneWidget);
    expect(find.text('Ainda não existem relatórios.'), findsOneWidget);
    await tester.tap(find.byKey(const Key('new-report')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('import-photo')));
    await tester.pumpAndSettle();
    expect(capture.picked, [ImageSource.camera, ImageSource.gallery]);
    // Cancelled pickers leave the operator on the same screen.
    expect(find.text('Novo relatório'), findsOneWidget);
  });

  testWidgets('documents hold reports and photographs; settings are secondary', (tester) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Documentos'));
    await tester.pumpAndSettle();
    expect(find.text('Relatórios guardados'), findsOneWidget);
    await tester.tap(find.byKey(const Key('open-photos')));
    await tester.pumpAndSettle();
    expect(find.text('Ainda não existem fotografias guardadas.'), findsOneWidget);
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open-settings')));
    await tester.pumpAndSettle();
    expect(find.text('Dados da oficina'), findsOneWidget);
    expect(find.text('Privacidade'), findsOneWidget);
    expect(find.text('Cópias de segurança'), findsOneWidget);
  });

  testWidgets('storage failure is shown and can be retried', (tester) async {
    var attempts = 0;
    await tester.pumpWidget(app(storage: () async {
      if (++attempts == 1) throw StateError('test');
      return ready();
    }));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Documentos'));
    await tester.pumpAndSettle();
    expect(find.text('Não foi possível abrir o armazenamento local.'), findsOneWidget);
    await tester.tap(find.text('Tentar novamente'));
    await tester.pumpAndSettle();
    expect(find.textContaining('em documentos e fotografias'), findsOneWidget);
  });

  test('Format bytes', () {
    expect(formatBytes(0), '0 B');
    expect(formatBytes(1024), '1.0 KB');
  });
}
