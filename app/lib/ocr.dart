import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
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
import 'report_page.dart';
import 'report_values.dart';
import 'screen_photo.dart';
import 'workshop_profile.dart';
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
      this.diagnostics = const {}, this.trace, this.screenCrop});

  /// Table region and tilt in the photograph, for the printed screen photo.
  final ScreenCrop? screenCrop;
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
      // Screens not interpreted yet keep the whole photograph: cropping to the
      // recognised text could cut gauges or diagrams without text.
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
        trace: trace,
        screenCrop: prepared == null ? null : screenCropFor(originalPage, prepared.scale));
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
  const OcrReviewPage({super.key, required this.photo, this.readText, this.workshop, this.loadDrafts});
  final File photo;
  final Future<OcrResult> Function(File)? readText;

  /// Saved manual corrections for this photograph (optional).
  final Future<Map<String, String?>> Function(File photo, List<ReferenceRow> rows)? loadDrafts;
  final WorkshopProfile? workshop;
  @override
  State<OcrReviewPage> createState() => _OcrReviewPageState();
}

/// The operator's screen after a photograph: the values as they will be
/// printed, optional vehicle identification and one action. Technical
/// detail and manual correction stay in the menu.
class _OcrReviewPageState extends State<OcrReviewPage> {
  final plate = TextEditingController();
  final vehicle = TextEditingController();
  VehicleIdentity get identity => VehicleIdentity.fromInput(plate.text, vehicle.text);
  OcrResult? result;
  Map<String, String?> reviewed = const {};
  bool busy = false;
  String? error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _read();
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
    setState(() { busy = true; error = null; result = null; });
    try {
      final read = widget.readText ?? OnDeviceOcr().read;
      final output = await read(widget.photo);
      Map<String, String?> drafts = const {};
      try {
        drafts = await (widget.loadDrafts ?? _savedDrafts)(widget.photo, output.referenceRows);
      } catch (_) {
        // Manual corrections are optional; the automatic reading stands.
      }
      if (mounted) setState(() { result = output; reviewed = drafts; });
    } catch (_) {
      if (mounted) {
        setState(() => error = 'Não foi possível ler esta fotografia. Fotografe de novo o ecrã inteiro, sem reflexos.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  static Future<Map<String, String?>> _savedDrafts(File photo, List<ReferenceRow> rows) =>
      ReferenceDraftStore(photo).load(ReferenceDraftStore.keys(rows));

  /// The client sheet never includes the photograph. The photo document is
  /// the only option for screens not interpreted yet, and a menu option
  /// (outside the normal flow) for the reference screen.
  Future<void> _generate(OcrResult current, ReportContent? content, {bool photoOnly = false}) async {
    if (busy) return;
    final kind = !photoOnly && current.kind == ScreenKind.reference && content != null
        ? ReportKind.reference : ReportKind.photoOnly;
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => ReportPage(
        kind: kind, rows: current.referenceRows, reviewed: reviewed,
        identity: identity, photo: widget.photo,
        screenCrop: kind == ReportKind.photoOnly ? current.screenCrop : null,
        workshop: widget.workshop ?? WorkshopProfile()),
    ));
  }

  Future<void> _menu(String action, OcrResult? current) async {
    switch (action) {
      case 'corrigir':
        if (current == null) return;
        await Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => ReferenceReviewPage(photo: widget.photo, rows: current.referenceRows, identity: identity)));
        try {
          final drafts = await (widget.loadDrafts ?? _savedDrafts)(widget.photo, current.referenceRows);
          if (mounted) setState(() => reviewed = drafts);
        } catch (_) {
          // Keep the previous corrections on screen.
        }
      case 'fotografia':
        await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('Fotografia')),
          body: InteractiveViewer(maxScale: 8, child: Center(child: Image.file(widget.photo,
            errorBuilder: (context, error, stack) => const Text('Fotografia indisponível.')))),
        )));
      case 'documento-fotografia':
        if (current == null) return;
        await _generate(current, null, photoOnly: true);
      case 'repetir':
        await _read();
      case 'diagnostico':
        if (current == null) return;
        await Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => OcrDiagnosticsPage(result: current)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = result;
    final reference = current != null && current.kind == ScreenKind.reference &&
        ReferencePdf.canPreview(current.referenceRows, reviewed);
    final content = reference ? ReportContent.fromRows(current.referenceRows, reviewed) : null;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Leitura'),
        actions: [
          PopupMenuButton<String>(
            key: const Key('reading-menu'),
            tooltip: 'Mais opções',
            enabled: !busy,
            onSelected: (action) => _menu(action, current),
            itemBuilder: (_) => [
              if (current != null && current.kind == ScreenKind.reference)
                const PopupMenuItem(value: 'corrigir', child: Text('Corrigir valores')),
              const PopupMenuItem(value: 'fotografia', child: Text('Ver fotografia')),
              if (current != null && current.kind == ScreenKind.reference)
                const PopupMenuItem(value: 'documento-fotografia',
                  child: Text('Documento com a fotografia do ecrã')),
              const PopupMenuItem(value: 'repetir', child: Text('Repetir leitura')),
              if (current != null)
                const PopupMenuItem(value: 'diagnostico', child: Text('Diagnóstico técnico')),
            ],
          ),
        ],
      ),
      // The one action stays on screen however long the table is.
      bottomNavigationBar: current == null ? null : SafeArea(child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: FilledButton.icon(
          key: Key(content != null ? 'generate-reference-pdf' : 'generate-photo-pdf'),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
          onPressed: busy || current.kind == ScreenKind.empty ? null : () => _generate(current, content),
          icon: const Icon(Icons.picture_as_pdf_outlined),
          label: Text(content != null ? 'Gerar relatório' : 'Gerar documento com a fotografia',
            style: const TextStyle(fontSize: 17)),
        ),
      )),
      body: SafeArea(child: Center(child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: current == null
            ? _progress(context)
            : ListView(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
                children: [
                  if (content != null) ...[
                    Text('Valores de referência', style: Theme.of(context).textTheme.headlineSmall),
                    const Text('Banco de dados CORGHI · especificação do fabricante',
                      style: TextStyle(color: Color(0xFF6B7280))),
                    const SizedBox(height: 8),
                    _vehicleFields(),
                    const SizedBox(height: 12),
                    if (content.needsCheck || content.hasUnread)
                      const _Notice('Os valores com * e os não lidos saem assinalados no relatório. '
                        'Para entregar sem marcas, confirme-os no ecrã do alinhador e corrija em ⋮ → Corrigir valores.'),
                    ReportValuesView(content: content),
                  ] else ...[
                    Text(current.kind == ScreenKind.empty
                        ? 'Não foi detetado texto' : 'Ecrã ainda não lido automaticamente',
                      style: Theme.of(context).textTheme.headlineSmall),
                    const SizedBox(height: 8),
                    Text(current.kind == ScreenKind.empty
                        ? 'Fotografe de novo o ecrã inteiro, de frente e sem reflexos.'
                        : 'Pode gerar um documento com a fotografia do ecrã, sem alterar os valores. '
                          'Se a imagem estiver pouco nítida, fotografe de novo.'),
                    const SizedBox(height: 16),
                    _vehicleFields(),
                  ],
                ],
              ),
      ))),
    );
  }

  Widget _progress(BuildContext context) => Padding(
    padding: const EdgeInsets.all(24),
    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      if (error == null) ...[
        const CircularProgressIndicator(),
        const SizedBox(height: 16),
        const Text('A ler os valores…', style: TextStyle(fontSize: 17)),
      ] else ...[
        Text(error!, textAlign: TextAlign.center,
          style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 16)),
        const SizedBox(height: 16),
        FilledButton(onPressed: busy ? null : _read, child: const Text('Tentar novamente')),
      ],
    ]),
  );

  Widget _vehicleFields() => Row(children: [
    Expanded(child: TextField(controller: plate, enabled: !busy, maxLength: 24,
      textCapitalization: TextCapitalization.characters,
      decoration: const InputDecoration(labelText: 'Matrícula (opcional)', counterText: ''))),
    const SizedBox(width: 12),
    Expanded(child: TextField(controller: vehicle, enabled: !busy, maxLength: 80,
      decoration: const InputDecoration(labelText: 'Veículo (opcional)', counterText: ''))),
  ]);
}

class _Notice extends StatelessWidget {
  const _Notice(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(color: const Color(0xFFFFF1DC), borderRadius: BorderRadius.circular(10)),
    child: Text(text),
  );
}

/// The printed table on screen: same rows, same marks, same order.
class ReportValuesView extends StatelessWidget {
  const ReportValuesView({super.key, required this.content});
  final ReportContent content;

  @override
  Widget build(BuildContext context) {
    const muted = Color(0xFF6B7280);
    // Parameter 5 : value 3, so «Desalinhamento» fits a 360 dp phone on one line.
    Widget cell(ReportValue v, {int flex = 3}) => Expanded(flex: flex, child: Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
      color: v.needsCheck ? const Color(0xFFFFF1DC) : null,
      alignment: Alignment.center,
      // One line always: a narrow phone scales the value down, never splits it.
      child: FittedBox(fit: BoxFit.scaleDown, child: Text(switch (v.kind) {
        ValueKind.empty => '-',
        ValueKind.unread => 'Não lido',
        _ => v.toString(),
      }, maxLines: 1, style: TextStyle(
        fontWeight: v.kind == ValueKind.value || v.needsCheck ? FontWeight.w700 : FontWeight.w400,
        fontStyle: v.kind == ValueKind.unread ? FontStyle.italic : FontStyle.normal,
        color: v.kind == ValueKind.value || v.needsCheck ? null : muted, fontSize: 13.5))),
    ));
    Widget header(String text, {int flex = 3, bool left = false}) => Expanded(flex: flex, child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
      child: Text(text, textAlign: left ? TextAlign.left : TextAlign.center,
        style: const TextStyle(color: muted, fontSize: 12, fontWeight: FontWeight.w600)),
    ));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final section in content.sections) ...[
        Container(
          color: const Color(0xFF1E2227),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Text('EIXO ${section.axle.toUpperCase()}',
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, letterSpacing: 1)),
        ),
        Row(children: [
          header('Parâmetro', flex: 5, left: true), header('Esq.'), header('Dir.'),
          header('Tol. −'), header('Tol. +'),
        ]),
        for (final line in section.lines)
          DecoratedBox(
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFE3E5E8)))),
            child: Row(children: [
              Expanded(flex: 5, child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                child: _WholeWordLabel(line.label))),
              if (line.global) cell(line.single, flex: 6) else ...[cell(line.left), cell(line.right)],
              cell(line.toleranceMinus),
              cell(line.tolerancePlus),
            ]),
          ),
        const SizedBox(height: 14),
      ],
    ]);
  }
}

/// Wraps between words only: the font shrinks just enough for the longest
/// word («Desalinhamento») to fit the column on narrow phones.
class _WholeWordLabel extends StatelessWidget {
  const _WholeWordLabel(this.text);
  final String text;
  static const size = 13.5;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, constraints) {
    final style = DefaultTextStyle.of(context).style.merge(const TextStyle(fontSize: size));
    final scaler = MediaQuery.textScalerOf(context);
    var fontSize = size;
    // Lines may break at spaces and after hyphens («Semi-|convergência»).
    for (final word in text.split(RegExp(r'\s+|(?<=-)'))) {
      final painter = TextPainter(text: TextSpan(text: word, style: style),
        textDirection: TextDirection.ltr, textScaler: scaler)..layout();
      if (painter.width > constraints.maxWidth) {
        fontSize = math.min(fontSize, size * constraints.maxWidth / painter.width * .97);
      }
      painter.dispose();
    }
    return Text(text, style: TextStyle(fontSize: fontSize));
  });
}

/// Assistance and development only: read counts, every candidate with its
/// pass, the raw text and the exportable trace. Not part of the daily flow.
class OcrDiagnosticsPage extends StatefulWidget {
  const OcrDiagnosticsPage({super.key, required this.result});
  final OcrResult result;
  @override
  State<OcrDiagnosticsPage> createState() => _OcrDiagnosticsPageState();
}

class _OcrDiagnosticsPageState extends State<OcrDiagnosticsPage> {
  bool busy = false;
  String? exportStatus;

  /// Operator-initiated only. Nothing is sent automatically.
  Future<void> _exportTrace(BuildContext buttonContext) async {
    final current = widget.result;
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
  Widget build(BuildContext context) {
    final current = widget.result;
    return Scaffold(
      appBar: AppBar(title: const Text('Diagnóstico técnico')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (current.trace != null) ...[
            const Text('Registo local da leitura para assistência: texto reconhecido, '
              'posições e tempos. Não inclui a fotografia.'),
            const SizedBox(height: 8),
            Builder(builder: (buttonContext) => OutlinedButton.icon(
              key: const Key('export-ocr-trace'),
              onPressed: busy ? null : () => _exportTrace(buttonContext),
              icon: const Icon(Icons.ios_share),
              label: const Text('Exportar diagnóstico da leitura'),
            )),
            if (exportStatus != null) Padding(
              padding: const EdgeInsets.only(top: 6), child: Text(exportStatus!)),
            const SizedBox(height: 16),
          ],
          if (current.kind == ScreenKind.reference) ...[
            _ReadSummary(rows: current.referenceRows),
            const SizedBox(height: 12),
            _ReferenceTables(result: current),
          ],
          const SizedBox(height: 16),
          Text('Texto reconhecido', style: Theme.of(context).textTheme.titleMedium),
          SelectableText(current.raw.trim().isEmpty ? 'Sem texto.' : current.raw),
        ],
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
