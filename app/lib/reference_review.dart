import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'corghi_reference.dart';

import 'reference_draft_store.dart';
import 'reference_pdf.dart';
import 'reference_pdf_archive.dart';
import 'reference_test_pdf_preview.dart';
import 'vehicle_identity.dart';
export 'reference_draft_store.dart' show validReferenceNotation;

class ReferencePdfPage extends StatefulWidget {
  const ReferencePdfPage({super.key, required this.rows, required this.reviewed, this.identity = const VehicleIdentity()});
  final List<ReferenceRow> rows;
  final Map<String, String?> reviewed;
  final VehicleIdentity identity;

  @override
  State<ReferencePdfPage> createState() => _ReferencePdfPageState();
}

class _ReferencePdfPageState extends State<ReferencePdfPage> {
  late final Future<Uint8List> _pdf;
  bool saved = false;
  bool archiveFailed = false;

  @override
  void initState() {
    super.initState();
    _pdf = _generate();
  }

  Future<Uint8List> _generate() async {
    final bytes = await ReferencePdf.preview(
      rows: widget.rows, reviewed: widget.reviewed, date: DateTime.now(), identity: widget.identity);
    try {
      await ReferencePdfArchive().save(bytes, identity: widget.identity);
      if (mounted) setState(() => saved = true);
    } catch (_) {
      if (mounted) setState(() => archiveFailed = true);
    }
    return bytes;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('PDF de referências · Teste')),
      body: Column(
        children: [
          if (saved)
            const Padding(padding: EdgeInsets.all(8), child: Text('PDF de teste guardado no dispositivo.')),
          if (archiveFailed)
            const Padding(padding: EdgeInsets.all(8), child: Text('Não foi possível guardar. O PDF continua disponível para visualizar.')),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Text('Partilha e impressão apenas para testes internos. Não entregar ao cliente.'),
          ),
          Expanded(child: referenceTestPdfPreview(_pdf)),
        ],
      ),
    );
  }
}

class ReferenceReviewPage extends StatefulWidget {
  const ReferenceReviewPage({super.key, required this.photo, required this.rows, this.identity = const VehicleIdentity()});
  final File photo;
  final List<ReferenceRow> rows;
  final VehicleIdentity identity;
  @override
  State<ReferenceReviewPage> createState() => _ReferenceReviewPageState();
}

class _ReferenceReviewPageState extends State<ReferenceReviewPage> {
  final Map<String, String?> reviewed = {};
  late final ReferenceDraftStore store;
  late final Set<String> allowed;
  bool loading = true;
  bool saving = false;
  bool loadFailed = false;
  String? status;

  @override
  void initState() {
    super.initState();
    store = ReferenceDraftStore(widget.photo);
    allowed = ReferenceDraftStore.keys(widget.rows);
    _load();
  }

  Future<void> _load() async {
    setState(() { loading = true; loadFailed = false; status = null; });
    try {
      final loaded = await store.load(allowed);
      if (!mounted) return;
      setState(() { reviewed.addAll(loaded); status = 'Rascunho local disponível.'; });
    } catch (_) {
      if (!mounted) return;
      setState(() { loadFailed = true; status = 'Não foi possível abrir o rascunho. Não foi alterado.'; });
    } finally {
      if (mounted) setState(() { loading = false; });
    }
  }
  static const labels = ['Global', 'ESQ.', 'DIR.', 'Tol. −', 'Tol. +'];
  List<int> columns(ReferenceRow row) => ReferenceDraftStore.columns(row);

  Future<void> edit(int i, int c) async {
    final row = widget.rows[i];
    if (loading || saving || loadFailed) return;
    final key = ReferenceDraftStore.key(row, c);
    final cell = row.cells[c];
    final choice = await showDialog<_Choice>(
      context: context,
      builder: (context) => _CellDialog(
        title: '${row.label} · ${labels[c]}',
        candidates: cell.candidates,
        initial: reviewed.containsKey(key) ? reviewed[key] ?? '' :
            (cell.conflict || cell.candidates.isEmpty ? '' : cell.display),
      ),
    );
    if (!mounted || choice == null) return;
    final updated = Map<String, String?>.of(reviewed);
    if (choice.reset) {
      updated.remove(key);
    } else {
      updated[key] = choice.value;
    }
    setState(() { saving = true; status = 'A guardar…'; });
    try {
      await store.save(updated, allowed);
      if (!mounted) return;
      setState(() {
        reviewed
          ..clear()
          ..addAll(updated);
        status = 'Alteração guardada no dispositivo.';
      });
    } catch (_) {
      if (mounted) setState(() { status = 'Não foi possível guardar. O valor anterior foi mantido.'; });
    } finally {
      if (mounted) setState(() { saving = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.rows.fold<int>(0, (total, row) => total + columns(row).length);
    return PopScope(
      canPop: !saving,
      child: Scaffold(
      appBar: AppBar(title: const Text('Rever referências')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text('Valores de referência, não medições de cliente. As correções ficam guardadas nesta captura. O PDF é apenas uma pré-visualização de referências.'),
            const SizedBox(height: 12),
            Image.file(widget.photo, width: double.infinity, fit: BoxFit.fitWidth,
              errorBuilder: (context, error, stack) => const Text('Fotografia indisponível.')),
            TextButton.icon(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (context) => Dialog(
                  child: InteractiveViewer(
                    maxScale: 6,
                    child: Image.file(widget.photo, fit: BoxFit.contain),
                  ),
                ),
              ),
              icon: const Icon(Icons.zoom_in),
              label: const Text('Ampliar fotografia original'),
            ),
            Text('${reviewed.length} de $count campos revistos',
              style: Theme.of(context).textTheme.titleMedium),
            LinearProgressIndicator(value: count == 0 ? 0 : reviewed.length / count),
            if (status != null) Text(status!),
            if (loadFailed) TextButton(onPressed: _load, child: const Text('Tentar abrir novamente')),
            const SizedBox(height: 8),
            const Text('Toque numa célula para confirmar, corrigir ou marcar como ausente.'),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: loading || saving || loadFailed ||
                  !ReferencePdf.canPreview(widget.rows, reviewed) ? null : () {
                final snapshot = Map<String, String?>.unmodifiable(reviewed);
                Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (context) => ReferencePdfPage(rows: widget.rows, reviewed: snapshot, identity: widget.identity),
                ));
              },
              icon: const Icon(Icons.picture_as_pdf_outlined),
              label: const Text('Pré-visualizar PDF de referências'),
            ),
            const Text('A correção é opcional. O PDF usa os valores lidos e as correções guardadas.'),

            for (final axle in ['Dianteiro', 'Traseiro']) ...[
              const SizedBox(height: 20),
              Text('Eixo $axle', style: Theme.of(context).textTheme.titleLarge),
              for (var i = 0; i < widget.rows.length; i++)
                if (widget.rows[i].axle == axle)
                  Card(
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(widget.rows[i].label, style: const TextStyle(fontWeight: FontWeight.w700)),
                          Wrap(spacing: 4, runSpacing: 4, children: [
                            for (final c in columns(widget.rows[i])) _cell(i, c),
                          ]),
                        ],
                      ),
                    ),
                  ),
            ],
            const SizedBox(height: 20),
            OutlinedButton(onPressed: saving ? null : () => Navigator.pop(context),
              child: const Text('Fechar revisão')),
          ],
        ),
      ),
      ),
    );
  }

  Widget _cell(int i, int c) {
    final key = ReferenceDraftStore.key(widget.rows[i], c);
    final done = reviewed.containsKey(key);
    final value = done ? reviewed[key] ?? 'Ausente' : widget.rows[i].cells[c].display;
    return SizedBox(
      width: 140,
      child: OutlinedButton(
        onPressed: loading || saving || loadFailed ? null : () => edit(i, c),
        child: Column(children: [
          Text(labels[c], style: const TextStyle(fontSize: 11)),
          Text(value, textAlign: TextAlign.center),
          Text(done ? 'Revisto' : 'Por rever', style: const TextStyle(fontSize: 10)),
        ]),
      ),
    );
  }
}

class _Choice {
  const _Choice(this.value, {this.reset = false});
  final String? value;
  final bool reset;
}

class _CellDialog extends StatefulWidget {
  const _CellDialog({required this.title, required this.candidates, required this.initial});
  final String title;
  final List<String> candidates;
  final String initial;
  @override
  State<_CellDialog> createState() => _CellDialogState();
}

class _CellDialogState extends State<_CellDialog> {
  late final TextEditingController controller;
  String? error;

  void _setSign(String sign) {
    final raw = controller.text.trim();
    final unsigned = raw.replaceFirst(RegExp(r'^[+−-]'), '');
    controller.text = '$sign$unsigned';
    controller.selection = TextSelection.collapsed(offset: controller.text.length);
    setState(() => error = null);
  }

  @override
  void initState() {
    super.initState();
    controller = TextEditingController(text: widget.initial);
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Compare com a fotografia original antes de confirmar.'),
          Wrap(spacing: 4, children: [
            for (final candidate in widget.candidates)
              ActionChip(label: Text(candidate), onPressed: () {
                controller.text = candidate;
                setState(() => error = null);
              }),
          ]),
          const SizedBox(height: 8),
          TextField(controller: controller, keyboardType: TextInputType.text,
            onChanged: (_) { if (error != null) setState(() => error = null); },
            decoration: InputDecoration(labelText: 'Valor com sinal e duas casas', hintText: '-01.75', errorText: error)),
          Wrap(spacing: 8, children: [
            OutlinedButton(onPressed: () => _setSign('+'), child: const Text('+ Positivo')),
            OutlinedButton(onPressed: () => _setSign('-'), child: const Text('− Negativo')),
          ]),
          const Text('Ao confirmar, o símbolo ° é acrescentado se faltar. Confirme o sinal e os algarismos na fotografia. Não é feita conversão de unidades.'),
        ],
      ),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
      TextButton(onPressed: () => Navigator.pop(context, const _Choice(null, reset: true)), child: const Text('Por rever')),
      TextButton(onPressed: () => Navigator.pop(context, const _Choice(null)), child: const Text('Ausente')),
      FilledButton(
        onPressed: () {
          final value = confirmedReferenceNotation(controller.text);
          if (value == null) {
            setState(() => error = 'Indique o sinal e duas casas (ex.: +00.00).');
            return;
          }
          Navigator.pop(context, _Choice(value));
        },
        child: const Text('Confirmar'),
      ),
    ],
  );
}
