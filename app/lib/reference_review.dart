import 'dart:io';
import 'package:flutter/material.dart';
import 'corghi_reference.dart';

/// Visible notation only: no conversion or report eligibility.
bool validReferenceNotation(String value) =>
    RegExp(r'^[+-][0-9]{1,3}[.,][0-9]{2}°$').hasMatch(value.trim());

class ReferenceReviewPage extends StatefulWidget {
  const ReferenceReviewPage({super.key, required this.photo, required this.rows});
  final File photo;
  final List<ReferenceRow> rows;
  @override
  State<ReferenceReviewPage> createState() => _ReferenceReviewPageState();
}

class _ReferenceReviewPageState extends State<ReferenceReviewPage> {
  final Map<String, String?> reviewed = {};
  static const labels = ['Global', 'ESQ.', 'DIR.', 'Tol. −', 'Tol. +'];
  List<int> columns(ReferenceRow row) => row.global ? [0, 3, 4] : [1, 2, 3, 4];

  Future<void> edit(int i, int c) async {
    final row = widget.rows[i];
    final key = '$i:$c';
    final cell = row.cells[c];
    final choice = await showDialog<_Choice>(
      context: context,
      builder: (context) => _CellDialog(
        title: row.label + ' · ' + labels[c],
        candidates: cell.candidates,
        initial: reviewed.containsKey(key) ? reviewed[key] ?? '' :
            (cell.conflict || cell.candidates.isEmpty ? '' : cell.display),
      ),
    );
    if (!mounted || choice == null) return;
    setState(() {
      if (choice.reset) {
        reviewed.remove(key);
      } else {
        reviewed[key] = choice.value;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.rows.fold<int>(0, (total, row) => total + columns(row).length);
    return Scaffold(
      appBar: AppBar(title: const Text('Rever referências')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text('Valores de referência, não medições de cliente. A revisão é temporária e não gera PDF.'),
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
            Text(reviewed.length.toString() + ' de $count campos revistos',
              style: Theme.of(context).textTheme.titleMedium),
            LinearProgressIndicator(value: count == 0 ? 0 : reviewed.length / count),
            const SizedBox(height: 8),
            const Text('Toque numa célula para confirmar, corrigir ou marcar como ausente.'),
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
            OutlinedButton(onPressed: () => Navigator.pop(context),
              child: const Text('Fechar revisão temporária')),
          ],
        ),
      ),
    );
  }

  Widget _cell(int i, int c) {
    final key = '$i:$c';
    final done = reviewed.containsKey(key);
    final value = done ? reviewed[key] ?? 'Ausente' : widget.rows[i].cells[c].display;
    return SizedBox(
      width: 140,
      child: OutlinedButton(
        onPressed: () => edit(i, c),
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
              ActionChip(label: Text(candidate), onPressed: () => controller.text = candidate),
          ]),
          TextField(controller: controller, keyboardType: TextInputType.text,
            decoration: InputDecoration(labelText: 'Valor tal como no ecrã', hintText: '-01.75°', errorText: error)),
          const Text('A notação é preservada. Não se presume a unidade angular.'),
        ],
      ),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
      TextButton(onPressed: () => Navigator.pop(context, const _Choice(null, reset: true)), child: const Text('Por rever')),
      TextButton(onPressed: () => Navigator.pop(context, const _Choice(null)), child: const Text('Ausente')),
      FilledButton(
        onPressed: () {
          final value = controller.text.trim();
          if (!validReferenceNotation(value)) {
            setState(() => error = 'Indique sinal, duas casas e °.');
            return;
          }
          Navigator.pop(context, _Choice(value));
        },
        child: const Text('Confirmar'),
      ),
    ],
  );
}
