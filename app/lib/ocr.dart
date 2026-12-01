import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'corghi_reference.dart';
import 'reference_read_counts.dart';
import 'reference_review.dart';
import 'reference_draft_store.dart' show ReferenceDraftStore;
import 'reference_pdf.dart';
import 'vehicle_identity.dart';
import 'ocr_preprocess.dart';
import 'ocr_trace.dart';
import 'app_info.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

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
  const OcrResult(this.raw, {this.referenceRows = const [], this.bluePass = false,
      this.diagnostics = const {}, this.trace});
  final Map<String, String> diagnostics;
  final List<ReferenceRow> referenceRows;
  final bool bluePass;
  final String raw;

  /// Local diagnostic record of this read, exported only on request.
  final OcrTrace? trace;
  ScreenKind get kind => classifyScreen(raw);
  // No report eligibility until the verified structured parser exists.
  bool get canIssueReport => false;
}

String _sha256File(String path) => sha256.convert(File(path).readAsBytesSync()).toString();

/// Cell evidence from the photograph on the device: one decode of the
/// original, ink per cell, then ML Kit on selected cell crops. Any failure
/// leaves the whole-image readings untouched.
class _LiveCellEvidence implements CellEvidence {
  _LiveCellEvidence(this.recognizer, this.prepared, this.photo, this.temp, this.trace);
  final TextRecognizer recognizer;
  final PreparedOcrImages prepared;
  final String photo;
  final Directory temp;
  final OcrTrace trace;
  List<FrontReadTarget> _targets = const [];
  CellCropResult? _crops;

  @override
  Future<CellMeasurement> measure(List<ReferenceRow> rows, List<FrontReadTarget> targets) async {
    final watch = Stopwatch()..start();
    _targets = targets;
    try {
      final result = await compute(prepareCellCrops, CellCropRequest(
        prepared: prepared.original, native: photo, nativeRaw: prepared.nativeRaw,
        sourceWidth: prepared.sourceWidth, sourceHeight: prepared.sourceHeight,
        scale: prepared.scale, destination: temp.path, targets: targets, rows: rows,
        limit: firstRereadLimit));
      _crops = result;
      trace.nativeCrops = result.native;
      for (var i = 0; i < targets.length && i < result.ink.length; i++) {
        final value = result.ink[i];
        if (value != null) trace.ink[targets[i].key] = value;
        final glare = i < result.glare.length ? result.glare[i] : null;
        if (glare != null) trace.glare[targets[i].key] = glare;
      }
      for (final entry in result.timings.entries) {
        trace.timings['cells.${entry.key}'] = entry.value;
      }
      return CellMeasurement(result.ink, result.glare);
    } catch (_) {
      return CellMeasurement(List.filled(targets.length, null));
    } finally {
      trace.timings['cells'] = watch.elapsedMilliseconds;
    }
  }

  @override
  Future<Map<FrontReadTarget, String>> read(List<FrontReadTarget> targets, OcrPass pass) async {
    final crops = _crops;
    if (crops == null) return const {};
    final watch = Stopwatch()..start();
    final files = pass == OcrPass.blueCrop ? crops.blue : crops.colour;
    final output = <FrontReadTarget, String>{};
    for (final target in targets) {
      final path = files[_targets.indexOf(target)];
      if (path == null) continue;
      try {
        final read = await recognizer.processImage(InputImage.fromFilePath(path));
        trace.crops.add(CropRead(pass, target, read.text));
        output[target] = read.text;
      } catch (_) {
        // A failed crop must not affect other values.
      }
    }
    trace.timings[pass.name] = watch.elapsedMilliseconds;
    return output;
  }
}

class OnDeviceOcr {
  static OcrItem _item(String text, Rect r, double? confidence,
          [List<OcrItem> symbols = const []]) =>
      OcrItem(text, r.center.dx, r.center.dy, r.width, r.height,
        confidence: confidence, symbols: symbols);

  static OcrPage _page(RecognizedText value) => OcrPage(value.text, [
    for (final block in value.blocks)
      for (final line in block.lines)
        OcrLine(_item(line.text, line.boundingBox, line.confidence), [
          for (final element in line.elements)
            _item(element.text, element.boundingBox, element.confidence, [
              for (final symbol in element.symbols)
                _item(symbol.text, symbol.boundingBox, symbol.confidence),
            ]),
        ]),
  ]);

  static String _passSummary(Iterable<ReferenceRow> rows, String axle) {
    const labels = {
      OcrPass.original: 'original',
      OcrPass.blue: 'azul',
      OcrPass.blueCrop: 'recorte adaptativo',
      OcrPass.originalCrop: 'recorte cor',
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
    final trace = OcrTrace(app: '$appVersion+$appBuild', createdAt: DateTime.now());
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    Directory? temp;
    try {
      String primary = image.path;
      PreparedOcrImages? prepared;
      try {
        temp = await Directory.systemTemp.createTemp('multipneus-ocr-');
        final watch = Stopwatch()..start();
        final images = await compute(prepareOcrImages, [image.path,
          '${temp.path}/original.png', '${temp.path}/blue.png', '${temp.path}/native.rgb']);
        prepared = images;
        primary = images.original;
        trace
          ..sourceWidth = images.sourceWidth
          ..sourceHeight = images.sourceHeight
          ..width = images.width
          ..height = images.height
          ..timings['prepare'] = watch.elapsedMilliseconds;
        for (final entry in images.timings.entries) {
          trace.timings['prepare.${entry.key}'] = entry.value;
        }
      } catch (_) {
        // Unsupported format or preprocessing failure: keep the original OCR.
      }
      try {
        trace.sourceSha256 = await compute(_sha256File, image.path);
      } catch (_) {
        // The hash only links a diagnostic to a photograph.
      }
      var watch = Stopwatch()..start();
      final result = await recognizer.processImage(InputImage.fromFilePath(primary));
      final originalPage = _page(result);
      trace
        ..original = originalPage
        ..timings['original'] = watch.elapsedMilliseconds;
      final kind = classifyScreen(result.text);
      if (kind != ScreenKind.reference) return OcrResult(result.text, trace: trace);
      OcrPage? bluePage;
      if (prepared != null) {
        try {
          watch = Stopwatch()..start();
          final second = await recognizer.processImage(InputImage.fromFilePath(prepared.blue));
          bluePage = _page(second);
          trace
            ..blue = bluePage
            ..timings['blue'] = watch.elapsedMilliseconds;
        } catch (_) {
          // Original pass remains usable; do not claim a successful second pass.
        }
      }
      final evidence = prepared != null && temp != null
          ? _LiveCellEvidence(recognizer, prepared, image.path, temp, trace)
          : null;
      final outcome = await interpretReferencePages(originalPage, bluePage, evidence);
      final duration = timer.elapsedMilliseconds;
      trace.timings['total'] = duration;
      final diagnostics = {...outcome.diagnostics};
      for (final axle in ['Dianteiro', 'Traseiro']) {
        diagnostics[axle] = '${diagnostics[axle] ?? ''} '
            '${_passSummary(outcome.rows, axle)}'
            '${axle == 'Dianteiro' ? ' Leitura total: $duration ms.' : ''}';
      }
      return OcrResult(result.text, referenceRows: outcome.rows,
        bluePass: bluePage != null, diagnostics: Map.unmodifiable(diagnostics),
        trace: trace);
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
  String? exportStatus;

  /// Operator-initiated only. Nothing is sent automatically.
  Future<void> _exportTrace(BuildContext buttonContext, OcrResult current) async {
    final trace = current.trace;
    if (busy || trace == null) return;
    final box = buttonContext.findRenderObject();
    final origin = box is RenderBox ? box.localToGlobal(Offset.zero) & box.size : null;
    setState(() { busy = true; exportStatus = null; });
    try {
      final temp = await getTemporaryDirectory();
      final stamp = DateTime.now().toUtc().toIso8601String().replaceAll(RegExp(r'[:.]'), '-');
      final file = File('${temp.path}/MULTIPNEUS-diagnostico-leitura-$stamp.json');
      await file.writeAsString(
        const JsonEncoder.withIndent(' ').convert(trace.toJson(rows: current.referenceRows)),
        flush: true);
      final shared = await SharePlus.instance.share(ShareParams(
        files: [XFile(file.path, mimeType: 'application/json')],
        sharePositionOrigin: origin,
      ));
      if (mounted) {
        setState(() => exportStatus = shared.status == ShareResultStatus.dismissed
          ? 'Partilha cancelada.' : 'Diagnóstico preparado para partilha.');
      }
    } catch (_) {
      if (mounted) setState(() => exportStatus = 'Não foi possível exportar o diagnóstico.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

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
                    key: const Key('technical-diagnostics'),
                    title: const Text('Diagnóstico técnico'),
                    children: [
                      if (current.trace != null) ...[
                        const Text('Registo local da leitura para assistência: texto reconhecido, '
                          'posições e tempos. Não inclui a fotografia.'),
                        const SizedBox(height: 8),
                        Builder(builder: (buttonContext) => OutlinedButton.icon(
                          key: const Key('export-ocr-trace'),
                          onPressed: busy ? null : () => _exportTrace(buttonContext, current),
                          icon: const Icon(Icons.ios_share),
                          label: const Text('Exportar diagnóstico da leitura'),
                        )),
                        if (exportStatus != null) Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(exportStatus!)),
                        const SizedBox(height: 12),
                      ],
                      SelectableText(current.raw.trim().isEmpty ? 'Sem texto.' : current.raw),
                    ],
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
            if (total.empty > 0) Text('${total.empty} campos vazios na fotografia'),
            if (total.unread > 0) Text('${total.unread} campos não lidos'),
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
    child: Text('$name: ${counts.clear}/${counts.applicable} sem avisos · '
      '${counts.uncertain} duvidosos · ${counts.unread} não lidos'
      '${counts.empty > 0 ? ' · ${counts.empty} vazios' : ''}'),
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
        const Text('— = sem leitura. Conflito = leituras divergentes. Nenhum valor está confirmado.'),
        if (result.diagnostics['Células'] != null)
          Text(result.diagnostics['Células']!, style: Theme.of(context).textTheme.bodySmall),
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
      Text(cell.emptyAtSource ? 'Vazio' : cell.display,
        style: const TextStyle(fontWeight: FontWeight.w600)),
      if (cell.inkContradiction) const Text('Sem texto na fotografia', style: TextStyle(fontSize: 11, color: Color(0xFF9A5200))),
      if (cell.conflict) Text(cell.candidates.join(' / '), style: const TextStyle(fontSize: 11)),
      if (!cell.conflict && cell.needsSignReview) const Text('Sinal a confirmar', style: TextStyle(fontSize: 11, color: Color(0xFF9A5200))),
      if (!cell.conflict && cell.needsFormatReview) const Text('Formato a confirmar', style: TextStyle(fontSize: 11, color: Color(0xFF9A5200))),
      if (!cell.conflict && cell.needsUnitReview) const Text('Unidade a confirmar', style: TextStyle(fontSize: 11, color: Color(0xFF9A5200))),
    ]),
  );
}
