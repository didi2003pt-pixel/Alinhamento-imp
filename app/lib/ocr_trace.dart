import 'corghi_reference.dart';
import 'reference_toe_consistency.dart';

/// One OCR element (word) or symbol as returned by the engine.
class OcrItem {
  const OcrItem(this.text, this.x, this.y, this.width, this.height,
      {this.confidence, this.symbols = const []});
  final String text;
  final double x;
  final double y;
  final double width;
  final double height;
  final double? confidence;
  final List<OcrItem> symbols;

  OcrBox box([OcrPass? pass]) => OcrBox(text, x, y, width, height, pass: pass);

  Map<String, Object?> toJson() => {
    't': text, 'x': _r(x), 'y': _r(y), 'w': _r(width), 'h': _r(height),
    if (confidence != null) 'c': _r(confidence!, 1000),
    if (symbols.isNotEmpty) 's': [for (final s in symbols) s.toJson()],
  };

  factory OcrItem.fromJson(Map<String, Object?> json) => OcrItem(
    json['t'] as String,
    (json['x'] as num).toDouble(), (json['y'] as num).toDouble(),
    (json['w'] as num).toDouble(), (json['h'] as num).toDouble(),
    confidence: (json['c'] as num?)?.toDouble(),
    symbols: [
      for (final s in (json['s'] as List?) ?? const [])
        OcrItem.fromJson((s as Map).cast<String, Object?>()),
    ],
  );
}

double _r(double value, [int precision = 10]) =>
    (value * precision).roundToDouble() / precision;

class OcrLine {
  const OcrLine(this.line, this.elements);
  final OcrItem line;
  final List<OcrItem> elements;

  Map<String, Object?> toJson() =>
      {...line.toJson(), 'e': [for (final e in elements) e.toJson()]};

  factory OcrLine.fromJson(Map<String, Object?> json) => OcrLine(
    OcrItem.fromJson(json),
    [for (final e in (json['e'] as List?) ?? const [])
      OcrItem.fromJson((e as Map).cast<String, Object?>())],
  );
}

/// Engine-independent output for one image. The parser consumes only this,
/// so a recorded device read can be replayed offline without ML Kit.
class OcrPage {
  const OcrPage(this.text, this.lines);
  final String text;
  final List<OcrLine> lines;

  List<OcrBox> lineBoxes() => [for (final l in lines) l.line.box()];
  List<OcrBox> wordBoxes() => [for (final l in lines) for (final e in l.elements) e.box()];

  /// Elements, whole lines and rejoined punctuation, all tagged with [pass].
  List<OcrBox> numberBoxes(OcrPass pass) {
    final elements = <OcrBox>[];
    final whole = <OcrBox>[];
    final joined = <OcrBox>[];
    for (final line in lines) {
      final words = [for (final e in line.elements) e.box(pass)];
      elements.addAll(words);
      whole.add(line.line.box(pass));
      joined.addAll(joinNumericPunctuation(words));
    }
    return [...elements, ...whole, ...joined];
  }

  Map<String, Object?> toJson() =>
      {'text': text, 'lines': [for (final l in lines) l.toJson()]};

  factory OcrPage.fromJson(Map<String, Object?> json) => OcrPage(
    json['text'] as String,
    [for (final l in json['lines'] as List)
      OcrLine.fromJson((l as Map).cast<String, Object?>())],
  );
}

Map<String, Object?> _targetJson(FrontReadTarget t) => {
  'axle': t.axle, 'label': t.label, 'column': t.column,
  'x': _r(t.x), 'y': _r(t.y), 'w': _r(t.width), 'h': _r(t.height),
};

FrontReadTarget _targetFromJson(Map<String, Object?> json) => FrontReadTarget(
  json['label'] as String, json['column'] as int,
  (json['x'] as num).toDouble(), (json['y'] as num).toDouble(),
  (json['w'] as num).toDouble(), (json['h'] as num).toDouble(),
  axle: json['axle'] as String,
);

class CropRead {
  const CropRead(this.pass, this.target, this.text);
  final OcrPass pass;
  final FrontReadTarget target;
  final String text;

  Map<String, Object?> toJson() =>
      {'pass': pass.name, 'text': text, 'target': _targetJson(target)};

  factory CropRead.fromJson(Map<String, Object?> json) => CropRead(
    OcrPass.values.byName(json['pass'] as String),
    _targetFromJson((json['target'] as Map).cast<String, Object?>()),
    json['text'] as String,
  );
}

/// Local diagnostic record of one photograph read. Contains recognised
/// screen text and geometry, never the photograph. Exported only on
/// explicit request by the operator.
class OcrTrace {
  OcrTrace({
    required this.app,
    required this.createdAt,
    this.sourceSha256,
    this.sourceWidth,
    this.sourceHeight,
    this.width,
    this.height,
    this.original,
    this.blue,
    List<CropRead>? crops,
    Map<String, double>? ink,
    Map<String, double>? glare,
    Map<String, int>? timings,
    this.nativeCrops,
  })  : crops = crops ?? [],
        ink = ink ?? {},
        glare = glare ?? {},
        timings = timings ?? {};

  static const schema = 1;
  final String app;
  final DateTime createdAt;
  String? sourceSha256;
  int? sourceWidth;
  int? sourceHeight;
  int? width;
  int? height;
  OcrPage? original;
  OcrPage? blue;
  bool? nativeCrops;
  final List<CropRead> crops;

  /// Measured ink per cell key (axle|label|column).
  final Map<String, double> ink;

  /// Measured near-white fraction per cell key. Absent in schema-1 traces
  /// recorded before 0.3.0-pilot.3; replay then treats glare as unknown.
  final Map<String, double> glare;
  final Map<String, int> timings;

  Map<String, Object?> toJson({List<ReferenceRow>? rows}) => {
    'format': 'multipneus-ocr-trace',
    'schema': schema,
    'app': app,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'image': {
      'sourceSha256': sourceSha256,
      'sourceWidth': sourceWidth, 'sourceHeight': sourceHeight,
      'width': width, 'height': height, 'nativeCrops': nativeCrops,
    },
    'timingsMs': timings,
    'passes': {
      if (original != null) 'original': original!.toJson(),
      if (blue != null) 'blue': blue!.toJson(),
    },
    'crops': [for (final c in crops) c.toJson()],
    'ink': {for (final e in ink.entries) e.key: _r(e.value, 10000)},
    'glare': {for (final e in glare.entries) e.key: _r(e.value, 10000)},
    if (rows != null) 'result': [
      for (final row in rows)
        {
          'axle': row.axle, 'label': row.label,
          'cells': [
            for (var c = 0; c < row.cells.length; c++)
              {
                'column': c,
                'display': row.cells[c].display,
                'candidates': row.cells[c].candidates,
                'review': row.cells[c].needsReview(c),
                'ink': row.cells[c].ink,
                'evidence': row.cells[c].inkEvidence?.name,
                'unitFromScreen': row.cells[c].unitFromScreen,
                'passes': [
                  for (final r in row.cells[c].readings)
                    '${r.pass?.name}:${r.value}${r.raw == null ? '' : ' (${r.raw})'}',
                ],
              },
          ],
        },
    ],
  };

  factory OcrTrace.fromJson(Map<String, Object?> json) {
    if (json['format'] != 'multipneus-ocr-trace' || json['schema'] != schema) {
      throw const FormatException('Registo de leitura incompatível.');
    }
    final image = (json['image'] as Map?)?.cast<String, Object?>() ?? const {};
    final passes = (json['passes'] as Map).cast<String, Object?>();
    Map<String, Object?>? page(String name) =>
        (passes[name] as Map?)?.cast<String, Object?>();
    return OcrTrace(
      app: json['app'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
      sourceSha256: image['sourceSha256'] as String?,
      sourceWidth: image['sourceWidth'] as int?,
      sourceHeight: image['sourceHeight'] as int?,
      width: image['width'] as int?,
      height: image['height'] as int?,
      nativeCrops: image['nativeCrops'] as bool?,
      original: page('original') == null ? null : OcrPage.fromJson(page('original')!),
      blue: page('blue') == null ? null : OcrPage.fromJson(page('blue')!),
      crops: [
        for (final c in (json['crops'] as List?) ?? const [])
          CropRead.fromJson((c as Map).cast<String, Object?>()),
      ],
      ink: {
        for (final e in ((json['ink'] as Map?) ?? const {}).entries)
          e.key as String: (e.value as num).toDouble(),
      },
      glare: {
        for (final e in ((json['glare'] as Map?) ?? const {}).entries)
          e.key as String: (e.value as num).toDouble(),
      },
      timings: {
        for (final e in ((json['timingsMs'] as Map?) ?? const {}).entries)
          e.key as String: (e.value as num).toInt(),
      },
    );
  }
}

/// Source of cell-level evidence after the whole-image passes: ink per
/// cell rectangle and targeted re-reads. Live on device, recorded in replay.
class CellMeasurement {
  const CellMeasurement(this.ink, [this.glare = const []]);

  /// Per target, null when unmeasurable.
  final List<double?> ink;
  final List<double?> glare;
}

abstract class CellEvidence {
  /// Ink and reflection per target.
  Future<CellMeasurement> measure(List<ReferenceRow> rows, List<FrontReadTarget> targets);

  /// Raw OCR text per re-read target for [pass].
  Future<Map<FrontReadTarget, String>> read(List<FrontReadTarget> targets, OcrPass pass);
}

class ReferenceReadOutcome {
  const ReferenceReadOutcome(this.rows, this.diagnostics);
  final List<ReferenceRow> rows;
  final Map<String, String> diagnostics;
}

const firstRereadLimit = 20;
const secondRereadLimit = 10;

/// The complete reference-table interpretation as a function of recorded
/// OCR output. Identical on device and in offline replay.
Future<ReferenceReadOutcome> interpretReferencePages(
    OcrPage original, OcrPage? blue, CellEvidence? cells) async {
  final numbers = [
    ...original.numberBoxes(OcrPass.original),
    if (blue != null) ...blue.numberBoxes(OcrPass.blue),
  ];
  final diagnostics = <String, String>{};
  final geometry = <FrontReadTarget>[];
  final screenText = '${original.text}\n${blue?.text ?? ''}';
  var rows = parseCorghiReference(original.lineBoxes(), original.wordBoxes(), numbers,
    diagnostics: diagnostics, cellTargets: geometry);
  // The unit is a property of the screen. Established before selecting
  // re-reads, so a cell missing only the degree glyph is not re-read.
  rows = applyScreenUnit(rows, establishScreenUnit(rows, screenText));
  if (cells != null && geometry.isNotEmpty) {
    final measurement = await cells.measure(rows, geometry);
    final ink = measurement.ink;
    rows = annotateInk(rows, geometry, ink, glare: measurement.glare);
    final first = selectRereadTargets(rows, geometry, limit: firstRereadLimit);
    final firstRead = await cells.read(first, OcrPass.blueCrop);
    rows = mergeCellReadings(rows, firstRead, pass: OcrPass.blueCrop);
    final second = remainingRereadTargets(rows, first, limit: secondRereadLimit);
    final secondRead = await cells.read(second, OcrPass.originalCrop);
    rows = mergeCellReadings(rows, secondRead, pass: OcrPass.originalCrop);
    final measured = ink.whereType<double>().length;
    final all = rows.expand((r) => r.cells);
    final empty = all.where((c) => c.emptyAtSource).length;
    final undetermined = all.where((c) =>
        c.candidates.isEmpty && c.inkEvidence == InkEvidence.undetermined).length;
    diagnostics['Células'] = '$measured de ${geometry.length} células medidas; '
        '$empty vazias na origem, $undetermined indeterminadas. Releitura: '
        '${first.length} recortes em contraste adaptativo, ${second.length} em cor original.';
  }
  final unit = establishScreenUnit(rows, screenText);
  rows = applyScreenUnit(rows, unit);
  final fromScreen = rows.expand((r) => r.cells).where((c) => c.unitFromScreen).length;
  diagnostics['Unidade'] = unit == null
      ? 'Unidade do ecrã não estabelecida: cada célula precisa do símbolo lido.'
      : 'Unidade do ecrã: $unit (símbolo lido em várias células, sem outra unidade no ecrã); '
        'aplicada a $fromScreen células sem o símbolo lido.';
  for (final axle in ['Dianteiro', 'Traseiro']) {
    diagnostics[axle] = '${diagnostics[axle] ?? ''} '
        '${toeConsistencyMessage(checkReferenceToe(rows, axle))}'.trim();
  }
  return ReferenceReadOutcome(rows, Map.unmodifiable(diagnostics));
}

/// Replays recorded ink and crop texts by cell key. Cells that a newer
/// parser selects but that were not read on the device stay unread.
class RecordedCellEvidence implements CellEvidence {
  RecordedCellEvidence(this.trace);
  final OcrTrace trace;

  @override
  Future<CellMeasurement> measure(List<ReferenceRow> rows, List<FrontReadTarget> targets) async =>
      CellMeasurement([for (final t in targets) trace.ink[t.key]],
        [for (final t in targets) trace.glare[t.key]]);

  @override
  Future<Map<FrontReadTarget, String>> read(List<FrontReadTarget> targets, OcrPass pass) async {
    final recorded = {
      for (final c in trace.crops.where((c) => c.pass == pass)) c.target.key: c.text,
    };
    return {
      for (final t in targets)
        if (recorded.containsKey(t.key)) t: recorded[t.key]!,
    };
  }
}

/// Offline replay of a device read. Requires the whole-image passes.
Future<ReferenceReadOutcome> replayTrace(OcrTrace trace) {
  final original = trace.original;
  if (original == null) {
    throw const FormatException('Registo sem leitura original.');
  }
  return interpretReferencePages(original, trace.blue, RecordedCellEvidence(trace));
}
