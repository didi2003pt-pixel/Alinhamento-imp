import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'corghi_reference.dart';
import 'reference_toe_consistency.dart';
import 'reference_read_counts.dart';
import 'reference_review.dart';
import 'reference_draft_store.dart' show ReferenceDraftStore;
import 'reference_pdf.dart';
import 'vehicle_identity.dart';
import 'ocr_preprocess.dart';

enum ScreenKind { empty, reference, unverified }

/// Deliberately conservative: unknown text is never classified as a measured result.
ScreenKind classifyScreen(String raw) {
  final normalised = raw.toLowerCase()
      .replaceAll(RegExp(r'[áàãâä]'), 'a')
      .replaceAll(RegExp(r'[éêèë]'), 'e')
      .replaceAll(RegExp(r'[íìîï]'), 'i')
      .replaceAll(RegExp(r'[óòõôö]'), 'o')
      .replaceAll(RegExp(r'[úùûü]'), 'u')
      .replaceAll('ç', 'c')
      .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
      .trim();
  if (normalised.isEmpty) return ScreenKind.empty;
  if (RegExp(r'resumo (dos |de )?dados (do )?banco').hasMatch(normalised) ||
      (normalised.contains('tolerancia') &&
          normalised.contains('ano inicial') &&
          normalised.contains('ano final') &&
          normalised.contains('diametro de referencia'))) {
    return ScreenKind.reference;
  }
  return ScreenKind.unverified;
}

class OcrResult {
  const OcrResult(this.raw, {this.referenceRows = const [], this.bluePass = false, this.diagnostics = const {}});
  final Map<String, String> diagnostics;
  final List<ReferenceRow> referenceRows;
  final bool bluePass;
  final String raw;
  ScreenKind get kind => classifyScreen(raw);
  // No report eligibility until the verified structured parser exists.
  bool get canIssueReport => false;
}

class OnDeviceOcr {
  static OcrBox _box(String text, Rect r, [OcrPass? pass]) =>
      OcrBox(text, r.center.dx, r.center.dy, r.width, r.height, pass: pass);
  static List<OcrBox> _lines(RecognizedText value) => [
    for (final b in value.blocks)
      for (final line in b.lines) _box(line.text, line.boundingBox),
  ];
  static List<OcrBox> _words(RecognizedText value) => [
    for (final b in value.blocks)
      for (final line in b.lines)
        for (final word in line.elements) _box(word.text, word.boundingBox),
  ];

  static List<OcrBox> _numbers(RecognizedText value, OcrPass pass) {
    final elements = <OcrBox>[];
    final lines = <OcrBox>[];
    final joined = <OcrBox>[];
    for (final block in value.blocks) {
      for (final line in block.lines) {
        final words = [
          for (final word in line.elements) _box(word.text, word.boundingBox, pass),
        ];
        elements.addAll(words);
        lines.add(_box(line.text, line.boundingBox, pass));
        joined.addAll(joinNumericPunctuation(words));
      }
    }
    return [...elements, ...lines, ...joined];
  }

  static String _passSummary(Iterable<ReferenceRow> rows, String axle) {
    const labels = {
      OcrPass.original: 'original',
      OcrPass.blue: 'azul',
      OcrPass.blueCrop: 'recorte azul',
      OcrPass.originalCrop: 'recorte original',
    };
    final counts = <OcrPass, int>{};
    final conflictPasses = <OcrPass>{};
    for (final row in rows.where((row) => row.axle == axle)) {
      for (final cell in row.cells) {
        final values = <OcrPass, Set<String>>{};
        for (final reading in cell.readings) {
          final pass = reading.pass;
          if (pass != null && cell.candidates.contains(reading.value)) {
            values.putIfAbsent(pass, () => {}).add(reading.value);
          }
        }
        for (final entry in values.entries) {
          counts.update(entry.key, (count) => count + entry.value.length,
            ifAbsent: () => entry.value.length);
        }
        if (cell.conflict) conflictPasses.addAll(values.keys);
      }
    }
    final countsText = labels.entries
        .map((entry) => '${entry.value} ${counts[entry.key] ?? 0}').join(', ');
    final conflictText = labels.entries
        .where((entry) => conflictPasses.contains(entry.key))
        .map((entry) => entry.value).join(', ');
    return 'Candidatos por passe (por célula): $countsText. '
        'Passes presentes nos conflitos: ${conflictText.isEmpty ? 'nenhum' : conflictText}.';
  }

  Future<OcrResult> read(File image) async {
    final timer = Stopwatch()..start();
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    Directory? temp;
    try {
      String primary = image.path;
      String? blue;
      try {
        temp = await Directory.systemTemp.createTemp('multipneus-ocr-');
        final paths = await compute(prepareOcrImages,
          [image.path, '${temp.path}/original.png', '${temp.path}/blue.png']);
        primary = paths[0];
        blue = paths[1];
      } catch (_) {
        // Unsupported format or preprocessing failure: keep the original OCR.
      }
      final result = await recognizer.processImage(InputImage.fromFilePath(primary));
      final kind = classifyScreen(result.text);
      if (kind != ScreenKind.reference) return OcrResult(result.text);
      final words = _words(result);
      final numbers = _numbers(result, OcrPass.original);
      var enhanced = false;
      if (blue != null) {
        try {
          final second = await recognizer.processImage(InputImage.fromFilePath(blue));
          numbers.addAll(_numbers(second, OcrPass.blue));
          enhanced = true;
        } catch (_) {
          // Original pass remains usable; do not claim a successful second pass.
        }
      }
      final diagnostics = <String, String>{};
      final targets = <FrontReadTarget>[];
      var rows = parseCorghiReference(_lines(result), words, numbers,
        diagnostics: diagnostics, frontTargets: targets);
      if (blue != null && temp != null && targets.isNotEmpty) {
        try {
          final selected = targets.take(15).toList();
          final crops = await compute(prepareFrontCrops,
            FrontCropRequest(blue, temp.path, selected));
          final recovered = <FrontReadTarget, String>{};
          var attempted = 0;
          for (var i = 0; i < crops.length; i++) {
            final path = crops[i];
            if (path == null) continue;
            try {
              attempted++;
              final read = await recognizer.processImage(InputImage.fromFilePath(path));
              final candidate = frontCropCandidate(read.text);
              if (candidate != null) recovered[selected[i]] = candidate;
            } catch (_) {
              // Failure of one crop does not discard the original reading.
            }
          }
          rows = mergeFrontReadings(rows, recovered, pass: OcrPass.blueCrop);
          diagnostics['Dianteiro'] = '${diagnostics['Dianteiro'] ?? ''} '
              'Segunda leitura: $attempted células isoladas; '
              '${recovered.length} candidatos adicionais, não confirmados.';
        } catch (_) {
          // Keep the first two OCR passes intact if targeted OCR is unavailable.
        }
      }
      if (blue != null && temp != null) {
        final selected = alternateFrontTargets(rows, targets);
        if (selected.isNotEmpty) {
          try {
            // The original prepared colour image shares the same geometry
            // as the blue pass. It may preserve signs lost by the filter.
            final crops = await compute(prepareFrontCrops,
              FrontCropRequest(primary, temp.path, selected, alternate: true));
            final recovered = <FrontReadTarget, String>{};
            var attempted = 0;
            for (var i = 0; i < crops.length; i++) {
              final path = crops[i];
              if (path == null) continue;
              try {
                attempted++;
                final read = await recognizer.processImage(InputImage.fromFilePath(path));
                final candidate = frontCropCandidate(read.text);
                if (candidate != null) recovered[selected[i]] = candidate;
              } catch (_) {
                // A failed crop must not affect other values.
              }
            }
            rows = mergeFrontReadings(rows, recovered, pass: OcrPass.originalCrop);
            diagnostics['Dianteiro'] = '${diagnostics['Dianteiro'] ?? ''} '
                'Contraste original: $attempted células; '
                '${recovered.length} candidatos adicionais, não confirmados.';
          } catch (_) {
            // Preserve all prior OCR results if the alternate pass fails.
          }
        }
      }
      final duration = timer.elapsedMilliseconds;
      for (final axle in ['Dianteiro', 'Traseiro']) {
        final consistency = checkReferenceToe(rows, axle);
        diagnostics[axle] = '${diagnostics[axle] ?? ''} '
            '${toeConsistencyMessage(consistency)} ${_passSummary(rows, axle)}'
            '${axle == 'Dianteiro' ? ' Leitura total: $duration ms.' : ''}';
      }
      return OcrResult(result.text, referenceRows: rows,
        bluePass: enhanced, diagnostics: Map.unmodifiable(diagnostics));
    } finally {
      try {
        await recognizer.close();
      } finally {
        if (temp != null) {
          try {
            await temp.delete(recursive: true);
          } catch (_) {
            // Temporary files are in the app cache, never in the document archive.
          }
        }
      }
    }
  }
}

class OcrReviewPage extends StatefulWidget {
  const OcrReviewPage({super.key, required this.photo, this.readText});
  final File photo;
  final Future<OcrResult> Function(File)? readText;
  @override
  State<OcrReviewPage> createState() => _OcrReviewPageState();
}

class _OcrReviewPageState extends State<OcrReviewPage> {
  final plate = TextEditingController();
  final vehicle = TextEditingController();
  VehicleIdentity get identity => VehicleIdentity.fromInput(plate.text, vehicle.text);
  OcrResult? result;
  bool busy = false;
  String? error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _read();
      }
    });
  }

  @override
  void dispose() {
    plate.dispose();
    vehicle.dispose();
    super.dispose();
  }

  Future<void> _read() async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
      result = null;
    });
    try {
      final read = widget.readText ?? OnDeviceOcr().read;
      final output = await read(widget.photo);
      if (mounted) {
        setState(() { result = output; });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          error = 'Não foi possível ler esta fotografia. Confirme se está legível e tente novamente.';
        });
      }
    } finally {
      if (mounted) {
        setState(() { busy = false; });
      }
    }
  }

  Future<void> _openReferencePdf(OcrResult current) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final rows = current.referenceRows;
      final reviewed = await ReferenceDraftStore(widget.photo).load(ReferenceDraftStore.keys(rows));
      if (!mounted) return;
      if (!ReferencePdf.canPreview(rows, reviewed)) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Não existem valores legíveis. Tente outra fotografia.')));
        return;
      }
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (context) => ReferencePdfPage(rows: rows, reviewed: Map.unmodifiable(reviewed), identity: identity),
      ));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Não foi possível abrir o PDF ou as correções guardadas.')));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = result;
    return Scaffold(
      appBar: AppBar(title: const Text('Leitura de fotografia')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                if (current == null) ...[
                  Text('Reconhecimento local', style: Theme.of(context).textTheme.headlineSmall),
                  const SizedBox(height: 8),
                  const Text('A leitura é automática e funciona no dispositivo.'),
                ],
                if (busy) const LinearProgressIndicator(),
                if (error != null) Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                ),
                if (current != null) ...[
                  Text(switch (current.kind) {
                    ScreenKind.reference => 'Leitura concluída',
                    ScreenKind.empty => 'Não foi detetado texto legível',
                    ScreenKind.unverified => 'Tipo de ecrã não confirmado',
                  }, style: Theme.of(context).textTheme.headlineSmall),
                  const SizedBox(height: 8),
                  if (current.kind == ScreenKind.reference) ...[
                    const Text('Valores de referência — não são medições de cliente.'),
                    const SizedBox(height: 12),
                    _ReadSummary(rows: current.referenceRows),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      key: const Key('generate-reference-pdf'),
                      onPressed: busy || !ReferencePdf.canPreview(current.referenceRows, const {})
                          ? null : () => _openReferencePdf(current),
                      icon: const Icon(Icons.picture_as_pdf_outlined),
                      label: const Text('Gerar PDF de referências'),
                    ),
                    ExpansionTile(
                      key: const Key('vehicle-optional'),
                      title: const Text('Identificar veículo (opcional)'),
                      children: [
                        const Text('Apenas se desejar associar este PDF a uma matrícula.'),
                        TextField(controller: plate, enabled: !busy,
                          textCapitalization: TextCapitalization.characters, maxLength: 24,
                          decoration: const InputDecoration(labelText: 'Matrícula')),
                        TextField(controller: vehicle, enabled: !busy, maxLength: 80,
                          decoration: const InputDecoration(labelText: 'Marca / modelo')),
                      ],
                    ),
                    OutlinedButton.icon(
                      onPressed: busy ? null : () => Navigator.of(context).push(MaterialPageRoute<void>(
                        builder: (context) => ReferenceReviewPage(photo: widget.photo, rows: current.referenceRows, identity: identity),
                      )),
                      icon: const Icon(Icons.edit_note),
                      label: const Text('Corrigir valores (opcional)'),
                    ),
                    const Text('Não precisa de corrigir os valores para gerar o PDF de teste. Os campos duvidosos ficam assinalados.'),
                    const SizedBox(height: 8),
                    ExpansionTile(
                      key: const Key('reference-details'),
                      title: const Text('Ver valores reconhecidos'),
                      children: [_ReferenceTables(result: current)],
                    ),
                  ] else
                    const Text('Este ecrã ainda não permite gerar um relatório.'),
                  ExpansionTile(
                    title: const Text('Ver fotografia original'),
                    children: [InteractiveViewer(
                      maxScale: 6,
                      child: Image.file(widget.photo, width: double.infinity, fit: BoxFit.fitWidth,
                        errorBuilder: (context, error, stack) => const Text('Fotografia indisponível.')),
                    )],
                  ),
                  OutlinedButton.icon(
                    onPressed: busy ? null : _read,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Repetir leitura'),
                  ),
                  ExpansionTile(
                    title: const Text('Texto bruto (diagnóstico)'),
                    children: [SelectableText(current.raw.trim().isEmpty ? 'Sem texto.' : current.raw)],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ReadSummary extends StatelessWidget {
  const _ReadSummary({required this.rows});
  final List<ReferenceRow> rows;

  @override
  Widget build(BuildContext context) {
    final total = ReferenceReadCounts.fromRows(rows);
    final front = ReferenceReadCounts.fromRows(rows.where((r) => r.axle == 'Dianteiro'));
    final rear = ReferenceReadCounts.fromRows(rows.where((r) => r.axle == 'Traseiro'));
    final priority = ReferenceReadCounts.fromRows(rows.where((r) =>
      r.axle == 'Dianteiro' && frontPriorityLabels.contains(r.label)));
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Leitura automática', style: Theme.of(context).textTheme.titleMedium),
            Text('${total.clear} campos sem avisos de leitura'),
            Text('${total.uncertain} campos duvidosos'),
            Text('${total.missing} campos sem leitura ou vazios na origem'),
            const SizedBox(height: 8),
            if (front.total > 0) _line('Dianteiro', front),
            if (priority.total > 0) _line('Dianteiro prioritário', priority),
            if (rear.total > 0) _line('Traseiro', rear),
            const SizedBox(height: 8),
            const Text('Sem avisos não significa verificado. Os números ainda não foram confirmados na fotografia.'),
          ],
        ),
      ),
    );
  }

  Widget _line(String name, ReferenceReadCounts counts) => Padding(
    padding: const EdgeInsets.only(top: 4),
    child: Text('$name: ${counts.clear}/${counts.total} sem avisos · '
      '${counts.uncertain} duvidosos · ${counts.missing} sem leitura/vazios'),
  );
}

class _ReferenceTables extends StatelessWidget {
  const _ReferenceTables({required this.result});
  final OcrResult result;
  @override
  Widget build(BuildContext context) {
    final rows = result.referenceRows;
    final found = rows.where((r) => r.hasCandidate).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Tabela CORGHI · Referências', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        Text('$found de ${rows.length} linhas com candidatos. ${result.bluePass ? 'Contraste azul processado.' : 'Apenas leitura original.'}'),
        const Text('— = não identificado ou não aplicável. Conflito = leituras divergentes. Nenhum valor está confirmado.'),
        for (final axle in ['Dianteiro', 'Traseiro']) ...[
          const SizedBox(height: 16),
          Text('Eixo $axle', style: Theme.of(context).textTheme.titleMedium),
          if (result.diagnostics[axle] != null)
            Padding(padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(result.diagnostics[axle]!, style: Theme.of(context).textTheme.bodySmall)),
          for (final row in rows.where((r) => r.axle == axle))
            Card(child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(row.label, style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Wrap(spacing: 12, runSpacing: 8, children: [
                    if (row.global) _cell('Global', row.cells[0]) else ...[
                      _cell('Esquerda', row.cells[1]),
                      _cell('Direita', row.cells[2]),
                    ],
                    _cell('Tol. −', row.cells[3]),
                    _cell('Tol. +', row.cells[4]),
                  ]),
                ],
              ),
            )),
        ],
      ],
    );
  }
  Widget _cell(String name, ReferenceCell cell) => SizedBox(
    width: 120,
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(name, style: const TextStyle(fontSize: 12)),
      Text(cell.display, style: const TextStyle(fontWeight: FontWeight.w600)),
      if (cell.conflict) Text(cell.candidates.join(' / '), style: const TextStyle(fontSize: 11)),
      if (!cell.conflict && cell.needsSignReview) const Text('Sinal a confirmar', style: TextStyle(fontSize: 11, color: Color(0xFF9A5200))),
      if (!cell.conflict && cell.needsFormatReview) const Text('Formato a confirmar', style: TextStyle(fontSize: 11, color: Color(0xFF9A5200))),
      if (!cell.conflict && cell.needsUnitReview) const Text('Unidade a confirmar', style: TextStyle(fontSize: 11, color: Color(0xFF9A5200))),
    ]),
  );
}
