import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'reference_test_pdf_preview.dart';
import 'reference_pdf_archive.dart';
import 'vehicle_identity.dart';

class ArchivedReference {
  const ArchivedReference(this.file, this.date, this.bytes, {this.identity = const VehicleIdentity(), this.metadataError = false});
  final VehicleIdentity identity;
  final bool metadataError;
  final File file;
  final DateTime date;
  final int bytes;

  String get label => '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}/${date.year} '
      '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}:'
      '${date.second.toString().padLeft(2, '0')}';
}

class ReferenceLibraryPage extends StatefulWidget {
  const ReferenceLibraryPage({super.key, this.load});
  final Future<List<ArchivedReference>> Function()? load;

  @override
  State<ReferenceLibraryPage> createState() => _ReferenceLibraryPageState();
}

class _ReferenceLibraryPageState extends State<ReferenceLibraryPage> {
  late Future<List<ArchivedReference>> _entries;
  String query = '';

  @override
  void initState() {
    super.initState();
    _entries = _load();
  }

  Future<List<ArchivedReference>> _load() async {
    if (widget.load != null) return widget.load!();
    final archive = ReferencePdfArchive();
    final files = await archive.list();
    return Future.wait(files.map((file) async {
      final stat = await file.stat();
      try {
        return ArchivedReference(file, stat.modified.toLocal(), stat.size,
          identity: await archive.identityFor(file));
      } catch (_) {
        return ArchivedReference(file, stat.modified.toLocal(), stat.size, metadataError: true);
      }
    }));
  }

  void _refresh() {
    setState(() => _entries = _load());
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('PDFs de teste'),
      actions: [
        IconButton(onPressed: _refresh, tooltip: 'Atualizar', icon: const Icon(Icons.refresh)),
      ],
    ),
    body: SafeArea(
      child: FutureBuilder<List<ArchivedReference>>(
        future: _entries,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Não foi possível abrir o arquivo local.'),
                TextButton(onPressed: _refresh, child: const Text('Tentar novamente')),
              ],
            ));
          }
          final all = snapshot.data ?? [];
          final visible = all.where((entry) => entry.label.contains(query.trim()) || entry.identity.matches(query)).toList();
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text('Referências CORGHI de teste, não relatórios de clientes.'),
              const SizedBox(height: 12),
              TextField(
                onChanged: (value) => setState(() => query = value),
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  labelText: 'Pesquisar por matrícula, veículo ou data',
                  hintText: 'AA-00-AA ou 27/11/2026',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              Text('${visible.length} de ${all.length} PDFs de teste'),
              if (all.isEmpty) const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Text('Ainda não existem PDFs de teste guardados.')),
              if (all.isNotEmpty && visible.isEmpty) const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Text('Não foram encontrados documentos.')),
              for (final entry in visible)
                Card(child: ListTile(
                  leading: const Icon(Icons.picture_as_pdf_outlined),
                  title: Text(entry.identity.isEmpty ? 'Referências CORGHI · ${entry.label}' :
                    [entry.identity.plate, entry.identity.vehicle].where((s) => s.isNotEmpty).join(' · ')),
                  subtitle: Text('${entry.label} · PDF de teste · ${(entry.bytes / 1024).toStringAsFixed(1)} KB'
                    '${entry.metadataError ? ' · Identificação indisponível' : ''}'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => _ArchivedPdfPage(file: entry.file),
                  )),
                )),
            ],
          );
        },
      ),
    ),
  );
}

class _ArchivedPdfPage extends StatefulWidget {
  const _ArchivedPdfPage({required this.file});
  final File file;
  @override
  State<_ArchivedPdfPage> createState() => _ArchivedPdfPageState();
}

class _ArchivedPdfPageState extends State<_ArchivedPdfPage> {
  late final Future<Uint8List> _bytes;

  @override
  void initState() {
    super.initState();
    _bytes = widget.file.readAsBytes();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('PDF guardado · Teste')),
    body: Column(
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Text('Partilha e impressão apenas para testes internos. Não entregar ao cliente.'),
        ),
        Expanded(child: referenceTestPdfPreview(_bytes)),
      ],
    ),
  );
}
