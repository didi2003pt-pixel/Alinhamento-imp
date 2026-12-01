import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'storage.dart';
import 'capture.dart';
import 'reference_library.dart';
import 'test_backup_page.dart';
import 'app_info.dart';

const brand = Color(0xFFB91C24);
const ink = Color(0xFF20242B);
const muted = Color(0xFF626A76);
const background = Color(0xFFF4F5F7);

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(AlignmentApp(loadStorage: LocalStorage.prepare));
}

class AlignmentApp extends StatelessWidget {
  const AlignmentApp({super.key, required this.loadStorage, this.captureService});
  final Future<StorageStatus> Function() loadStorage;
  final CaptureService? captureService;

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
          fontFamily: null,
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
        home: Workspace(loadStorage: loadStorage, captureService: captureService),
      );
}

class Workspace extends StatefulWidget {
  const Workspace({super.key, required this.loadStorage, this.captureService});
  final Future<StorageStatus> Function() loadStorage;
  final CaptureService? captureService;
  @override
  State<Workspace> createState() => _WorkspaceState();
}

class _WorkspaceState extends State<Workspace> {
  int tab = 0;
  late final CaptureService captureService;
  late Future<StorageStatus> storage;
  @override
  void initState() {
    super.initState();
    storage = widget.loadStorage();
    captureService = widget.captureService ?? LocalCaptureService();
  }

  void navigate(int index) => setState(() => tab = index);
  void retry() {
    final next = widget.loadStorage();
    setState(() {
      storage = next;
    });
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
              tooltip: 'Abrir definições',
              onPressed: () => navigate(3),
              icon: const Icon(Icons.settings_outlined),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: SafeArea(
          top: false,
          child: FutureBuilder<StorageStatus>(
            future: storage,
            builder: (context, snapshot) {
              final status = snapshot.data;
              final failed = snapshot.hasError;
              final Widget page = switch (tab) {
                0 => _home(status, failed),
                1 => _capture(),
                2 => _documents(status, failed),
                _ => _settings(status, failed),
              };
              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: ListView(
                    key: PageStorageKey('page-$tab'),
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                    children: [page],
                  ),
                ),
              );
            },
          ),
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: navigate,
          destinations: const [
            NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home, color: brand), label: 'Início'),
            NavigationDestination(icon: Icon(Icons.camera_alt_outlined), selectedIcon: Icon(Icons.camera_alt, color: brand), label: 'Capturar'),
            NavigationDestination(icon: Icon(Icons.folder_open_outlined), selectedIcon: Icon(Icons.folder, color: brand), label: 'Documentos'),
            NavigationDestination(icon: Icon(Icons.tune), selectedIcon: Icon(Icons.tune, color: brand), label: 'Definições'),
          ],
        ),
      );

  Widget _home(StorageStatus? status, bool failed) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeading('Área de trabalho', 'Gestão de relatórios de alinhamento'),
          const SizedBox(height: 22),
          Material(
            color: brand,
            borderRadius: BorderRadius.circular(22),
            child: InkWell(
              key: const Key('new-report'),
              borderRadius: BorderRadius.circular(22),
              onTap: () => navigate(1),
              child: const Padding(
                padding: EdgeInsets.all(22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Icon(Icons.camera_alt_outlined, color: Colors.white, size: 38),
                      Spacer(),
                      Icon(Icons.arrow_outward, color: Colors.white),
                    ]),
                    SizedBox(height: 24),
                    Text('Novo alinhamento', style: TextStyle(color: Colors.white, fontSize: 25, fontWeight: FontWeight.w800)),
                    SizedBox(height: 5),
                    Text('Fotografar resultados e gerar relatório PDF.', style: TextStyle(color: Colors.white, fontSize: 15)),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(child: Metric(label: 'Hoje', value: status?.today.toString() ?? '—', icon: Icons.today_outlined)),
            const SizedBox(width: 12),
            Expanded(child: Metric(label: 'Total', value: status?.total.toString() ?? '—', icon: Icons.description_outlined)),
          ]),
          const SizedBox(height: 24),
          Row(children: [
            Expanded(child: Text('Documentos recentes', style: Theme.of(context).textTheme.titleLarge)),
            TextButton(onPressed: () => navigate(2), child: const Text('Ver todos')),
          ]),
          const SizedBox(height: 8),
          _documentState(status, failed),
          const SizedBox(height: 16),
          _storageCard(status, failed),
        ],
      );

  Widget _capture() => CapturePage(
        service: captureService,
        onStorageChanged: retry,
        onBack: () => navigate(0),
      );

  Widget _documents(StorageStatus? status, bool failed) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeading('Biblioteca de documentos', 'Relatórios PDF guardados neste dispositivo.'),
          const SizedBox(height: 22),
          FilledButton.icon(
            onPressed: () async {
              await Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => const ReferenceLibraryPage(),
              ));
              if (mounted) retry();
            },
            icon: const Icon(Icons.picture_as_pdf_outlined),
            label: const Text('Consultar PDFs de teste'),
          ),
          const SizedBox(height: 12),
          _documentState(status, failed),
          const SizedBox(height: 16),
          _storageCard(status, failed),
        ],
      );

  Widget _settings(StorageStatus? status, bool failed) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeading('Definições', 'Armazenamento e informação da aplicação.'),
          const SizedBox(height: 22),
          _storageCard(status, failed),
          const SizedBox(height: 12),
          const Panel(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Privacidade', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
              SizedBox(height: 8),
              Text('A aplicação não comunica com a máquina CORGHI. Nesta versão não envia dados para servidores.'),
              SizedBox(height: 12),
              Text('Exportação e restauro de arquivos de teste disponíveis nesta versão experimental. Não utilizar para dados reais de clientes nesta fase.', style: TextStyle(color: muted)),
            ],
          )),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => const TestBackupPage(),
            )),
            icon: const Icon(Icons.archive_outlined),
            label: const Text('Cópias de segurança de teste'),
          ),
          const SizedBox(height: 12),
          const Panel(child: Row(children: [
            Icon(Icons.info_outline, color: muted),
            SizedBox(width: 12),
            Expanded(child: Text('Versão $appVersion ($appBuild) · Preparação do piloto')),
          ])),
        ],
      );

  Widget _documentState(StorageStatus? status, bool failed) {
    if (failed) {
      return Panel(child: Column(children: [
        const Text('Não foi possível abrir o armazenamento local.'),
        TextButton(onPressed: retry, child: const Text('Tentar novamente')),
      ]));
    }
    if (status == null) {
      return const Panel(child: Center(child: CircularProgressIndicator()));
    }
    return Panel(child: Column(children: [
      const Icon(Icons.folder_open_outlined, size: 38, color: muted),
      const SizedBox(height: 10),
      Text(status.total == 0 ? 'Ainda não existem relatórios' : '${status.total} relatórios guardados',
        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16), textAlign: TextAlign.center),
      const SizedBox(height: 6),
      const Text('Os PDFs de referências de teste estão separados dos relatórios de clientes.', textAlign: TextAlign.center, style: TextStyle(color: muted)),
    ]));
  }

  Widget _storageCard(StorageStatus? status, bool failed) => Panel(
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
                Text(failed ? 'Indisponível' : status == null ? 'A preparar…' : '${formatBytes(status.documentBytes)} em documentos e fotografias', style: const TextStyle(color: muted)),
                if (failed) TextButton(onPressed: retry, child: const Text('Tentar novamente')),
              ],
            )),
          ],
        ),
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

class Metric extends StatelessWidget {
  const Metric({super.key, required this.label, required this.value, required this.icon});
  final String label;
  final String value;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: muted),
            const SizedBox(height: 10),
            Text(value, style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: ink)),
            Text('$label · Relatórios', style: const TextStyle(color: muted, fontSize: 12)),
          ],
        ),
      );
}
