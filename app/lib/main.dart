import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:image_picker/image_picker.dart';
import 'storage.dart';
import 'capture.dart';
import 'ocr.dart';
import 'reference_library.dart';
import 'test_backup_page.dart';
import 'app_info.dart';
import 'workshop_profile.dart';

const brand = Color(0xFFB91C24);
const ink = Color(0xFF20242B);
const muted = Color(0xFF626A76);
const background = Color(0xFFF4F5F7);

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(AlignmentApp(loadStorage: LocalStorage.prepare));
}

class AlignmentApp extends StatelessWidget {
  const AlignmentApp({super.key, required this.loadStorage, this.captureService,
      this.loadReports, this.workshop});
  final Future<StorageStatus> Function() loadStorage;
  final CaptureService? captureService;
  final Future<List<ArchivedReference>> Function()? loadReports;
  final WorkshopProfile? workshop;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'MULTIPNEUS Alignment Center',
        debugShowCheckedModeBanner: false,
        locale: const Locale('pt', 'PT'),
        supportedLocales: const [Locale('pt', 'PT')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(seedColor: brand),
          scaffoldBackgroundColor: background,
          textTheme: const TextTheme(
            headlineMedium: TextStyle(fontWeight: FontWeight.w800, color: ink),
            titleLarge: TextStyle(fontWeight: FontWeight.w700, color: ink),
            bodyMedium: TextStyle(color: ink, height: 1.4),
          ),
          navigationBarTheme: const NavigationBarThemeData(
            backgroundColor: Colors.white,
            indicatorColor: Color(0xFFFBE4E5),
          ),
        ),
        home: Workspace(loadStorage: loadStorage, captureService: captureService,
          loadReports: loadReports, workshop: workshop),
      );
}

class Workspace extends StatefulWidget {
  const Workspace({super.key, required this.loadStorage, this.captureService,
      this.loadReports, this.workshop});
  final Future<StorageStatus> Function() loadStorage;
  final CaptureService? captureService;
  final Future<List<ArchivedReference>> Function()? loadReports;
  final WorkshopProfile? workshop;
  @override
  State<Workspace> createState() => _WorkspaceState();
}

/// Two places only: a new report (photograph or import) and the documents
/// already produced. Settings and technical tools are secondary.
class _WorkspaceState extends State<Workspace> {
  int tab = 0;
  late final CaptureService captureService;
  late Future<StorageStatus> storage;
  late Future<List<ArchivedReference>> reports;
  bool busy = false;
  String? message;

  @override
  void initState() {
    super.initState();
    storage = _loadStorage();
    reports = _loadReports();
    captureService = widget.captureService ?? LocalCaptureService();
    WidgetsBinding.instance.addPostFrameCallback((_) => _recover());
  }

  /// The storage card shows the failure; until it is opened the error must
  /// not surface as an unhandled asynchronous error.
  Future<StorageStatus> _loadStorage() {
    final future = widget.loadStorage();
    future.ignore();
    return future;
  }

  Future<List<ArchivedReference>> _loadReports() =>
      (widget.loadReports ?? loadArchivedReferences)();

  void retry() {
    final nextStorage = _loadStorage();
    final nextReports = _loadReports();
    setState(() {
      storage = nextStorage;
      reports = nextReports;
    });
  }

  /// Android may restart the app while the camera is open; the photograph
  /// taken is then recovered and read as usual.
  Future<void> _recover() async {
    try {
      final image = await captureService.recover();
      if (image == null || !mounted) return;
      final file = await captureService.save(image);
      retry();
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => OcrReviewPage(photo: file)));
      if (mounted) retry();
    } catch (_) {
      // Nothing to recover, or the recovered image is unusable.
    }
  }

  Future<void> _capture(ImageSource source) async {
    if (busy) return;
    setState(() { busy = true; message = null; });
    final error = await captureAndOpen(context, captureService, source, onStored: retry);
    if (!mounted) return;
    setState(() { busy = false; message = error; });
    retry();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          backgroundColor: background,
          surfaceTintColor: Colors.transparent,
          toolbarHeight: 76,
          title: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text.rich(TextSpan(
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: -1, color: ink),
                children: [
                  TextSpan(text: 'MULTI'),
                  TextSpan(text: 'PNEUS', style: TextStyle(color: brand)),
                ],
              )),
              Text('ALIGNMENT CENTER', style: TextStyle(fontSize: 10, letterSpacing: 2, color: muted, fontWeight: FontWeight.w600)),
            ],
          ),
          actions: [
            IconButton(
              key: const Key('open-settings'),
              tooltip: 'Definições',
              onPressed: () async {
                await Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => SettingsPage(storage: storage, onRetry: retry,
                    workshop: widget.workshop ?? WorkshopProfile())));
                if (mounted) retry();
              },
              icon: const Icon(Icons.settings_outlined),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: ListView(
                key: PageStorageKey('page-$tab'),
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                children: [tab == 0 ? _home() : _documents()],
              ),
            ),
          ),
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: (index) => setState(() => tab = index),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home, color: brand), label: 'Início'),
            NavigationDestination(icon: Icon(Icons.folder_open_outlined), selectedIcon: Icon(Icons.folder, color: brand), label: 'Documentos'),
          ],
        ),
      );

  Widget _home() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeading('Novo relatório', 'Fotografe o ecrã do alinhador CORGHI.'),
          const SizedBox(height: 22),
          FilledButton.icon(
            key: const Key('new-report'),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(72),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))),
            onPressed: busy ? null : () => _capture(ImageSource.camera),
            icon: const Icon(Icons.camera_alt_outlined, size: 30),
            label: const Text('Fotografar ecrã', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            key: const Key('import-photo'),
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(60),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))),
            onPressed: busy ? null : () => _capture(ImageSource.gallery),
            icon: const Icon(Icons.photo_library_outlined),
            label: const Text('Importar fotografia', style: TextStyle(fontSize: 17)),
          ),
          const SizedBox(height: 10),
          const Text('Enquadre o ecrã inteiro, de frente e sem reflexos.',
            textAlign: TextAlign.center, style: TextStyle(color: muted)),
          if (busy) const Padding(padding: EdgeInsets.only(top: 12), child: LinearProgressIndicator()),
          if (message != null)
            Padding(padding: const EdgeInsets.only(top: 12),
              child: Text(message!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
          const SizedBox(height: 28),
          Row(children: [
            Expanded(child: Text('Relatórios recentes', style: Theme.of(context).textTheme.titleLarge)),
            TextButton(onPressed: () => setState(() => tab = 1), child: const Text('Ver todos')),
          ]),
          const SizedBox(height: 4),
          _recent(),
        ],
      );

  Widget _recent() => FutureBuilder<List<ArchivedReference>>(
        future: reports,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()));
          }
          final entries = snapshot.data ?? const <ArchivedReference>[];
          if (snapshot.hasError || entries.isEmpty) {
            return const Panel(child: Text('Ainda não existem relatórios.', textAlign: TextAlign.center,
              style: TextStyle(color: muted)));
          }
          return Column(children: [
            for (final entry in entries.take(3))
              Card(child: ListTile(
                leading: const Icon(Icons.picture_as_pdf_outlined, color: brand),
                title: Text(entry.identity.isEmpty ? 'Relatório'
                  : [entry.identity.plate, entry.identity.vehicle].where((s) => s.isNotEmpty).join(' · ')),
                subtitle: Text(entry.label),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => ArchivedPdfPage(file: entry.file, entry: entry))),
              )),
          ]);
        },
      );

  Widget _documents() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeading('Documentos', 'Relatórios e fotografias guardados neste dispositivo.'),
          const SizedBox(height: 22),
          FilledButton.icon(
            key: const Key('open-reports'),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
            onPressed: () async {
              await Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => ReferenceLibraryPage(load: widget.loadReports)));
              if (mounted) retry();
            },
            icon: const Icon(Icons.picture_as_pdf_outlined),
            label: const Text('Relatórios guardados'),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            key: const Key('open-photos'),
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(56)),
            onPressed: () async {
              await Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => SavedCapturesPage(service: captureService, onStorageChanged: retry)));
              if (mounted) retry();
            },
            icon: const Icon(Icons.photo_library_outlined),
            label: const Text('Fotografias guardadas'),
          ),
          const SizedBox(height: 16),
          StorageCard(storage: storage, onRetry: retry),
        ],
      );
}

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, required this.storage, required this.onRetry, required this.workshop});
  final Future<StorageStatus> storage;
  final VoidCallback onRetry;
  final WorkshopProfile workshop;
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final workshopText = TextEditingController();
  String? saved;

  @override
  void initState() {
    super.initState();
    widget.workshop.load().then((lines) {
      if (mounted) workshopText.text = lines.join('\n');
    });
  }

  @override
  void dispose() {
    workshopText.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    try {
      await widget.workshop.save(workshopText.text);
      if (mounted) setState(() => saved = 'Dados da oficina guardados.');
    } catch (_) {
      if (mounted) setState(() => saved = 'Não foi possível guardar.');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Definições')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Panel(child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Dados da oficina', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
            const SizedBox(height: 6),
            const Text('Opcional. Até 4 linhas (morada, telefone, e-mail) impressas no cabeçalho dos relatórios.',
              style: TextStyle(color: muted)),
            const SizedBox(height: 10),
            TextField(
              key: const Key('workshop-lines'),
              controller: workshopText,
              minLines: 2, maxLines: WorkshopProfile.maxLines,
              decoration: const InputDecoration(border: OutlineInputBorder()),
            ),
            const SizedBox(height: 8),
            FilledButton(onPressed: _save, child: const Text('Guardar')),
            if (saved != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(saved!)),
          ],
        )),
        const SizedBox(height: 12),
        StorageCard(storage: widget.storage, onRetry: widget.onRetry),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => const TestBackupPage(),
          )),
          icon: const Icon(Icons.archive_outlined),
          label: const Text('Cópias de segurança'),
        ),
        const SizedBox(height: 12),
        const Panel(child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Privacidade', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
            SizedBox(height: 8),
            Text('A aplicação não comunica com a máquina CORGHI e não envia dados para servidores. '
              'Tudo fica neste dispositivo.'),
          ],
        )),
        const SizedBox(height: 12),
        Panel(child: Row(children: [
          const Icon(Icons.info_outline, color: muted),
          const SizedBox(width: 12),
          Expanded(child: Text('Versão $appVersion ($appBuild)${pilotRelease ? ' · piloto' : ''}')),
        ])),
      ],
    ),
  );
}

class StorageCard extends StatelessWidget {
  const StorageCard({super.key, required this.storage, required this.onRetry});
  final Future<StorageStatus> storage;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => FutureBuilder<StorageStatus>(
    future: storage,
    builder: (context, snapshot) {
      final status = snapshot.data;
      final failed = snapshot.hasError;
      return Panel(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.storage_outlined, color: muted, size: 26),
            const SizedBox(width: 12),
            Expanded(child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Armazenamento local', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(failed ? 'Não foi possível abrir o armazenamento local.' : status == null ? 'A preparar…'
                  : '${formatBytes(status.documentBytes)} em documentos e fotografias', style: const TextStyle(color: muted)),
                if (failed) TextButton(onPressed: onRetry, child: const Text('Tentar novamente')),
              ],
            )),
          ],
        ),
      );
    },
  );
}

String formatBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

class SectionHeading extends StatelessWidget {
  const SectionHeading(this.title, this.subtitle, {super.key});
  final String title;
  final String subtitle;
  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 6),
          Text(subtitle, style: const TextStyle(color: muted, fontSize: 15)),
        ],
      );
}

class Panel extends StatelessWidget {
  const Panel({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFE6E8EB)),
        ),
        child: child,
      );
}
