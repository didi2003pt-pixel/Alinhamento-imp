import 'dart:math' as math;

/// Coordinates of an OCR line or element, in the same oriented image.
class OcrBox {
  const OcrBox(this.text, this.x, this.y, this.width, this.height);
  final String text;
  final double x;
  final double y;
  final double width;
  final double height;
}

String _normal(String text) => text.toLowerCase()
    .replaceAll(RegExp(r'[áàãâä]'), 'a')
    .replaceAll(RegExp(r'[éêèë]'), 'e')
    .replaceAll(RegExp(r'[íìîï]'), 'i')
    .replaceAll(RegExp(r'[óòõôö]'), 'o')
    .replaceAll(RegExp(r'[úùûü]'), 'u')
    .replaceAll('ç', 'c')
    .replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();

class ReferenceCell {
  const ReferenceCell(this.candidates);
  final List<String> candidates;
  bool get conflict => candidates.length > 1;
  String get display => candidates.isEmpty ? '—' :
      conflict ? 'Conflito' : candidates.single;
}

class ReferenceRow {
  const ReferenceRow(this.axle, this.label, this.global, this.cells);
  final String axle;
  final String label;
  final bool global;
  // Global, left, right, tolerance -, tolerance +.
  final List<ReferenceCell> cells;
  bool get hasCandidate => cells.any((cell) => cell.candidates.isNotEmpty);
}

class _Spec {
  const _Spec(this.label, this.global);
  final String label;
  final bool global;
}

const _front = [
  _Spec('Convergência total', true),
  _Spec('Semi-convergência', false),
  _Spec('Cambagem', false),
  _Spec('Ângulo de avanço', false),
  _Spec('Incl. King Pin', false),
  _Spec('Ângulo incluso', false),
  _Spec('Dif. ângulo de esterçamento', true),
  _Spec('Esterçamento máx. Interno', true),
  _Spec('Esterçamento máx. Externo', true),
  _Spec('Desalinhamento (set-back)', true),
];
const _rear = [
  _Spec('Convergência total', true),
  _Spec('Semi-convergência', false),
  _Spec('Cambagem', false),
  _Spec('Desalinhamento (set-back)', true),
  _Spec('Ângulo de impulso', true),
];

bool _starts(String text, String name) {
  final n = _normal(text);
  final expected = _normal(name);
  return n == expected || n.startsWith('$expected ');
}

OcrBox? _unique(Iterable<OcrBox> boxes) {
  final list = boxes.toList();
  return list.length == 1 ? list.single : null;
}

/// Do not treat punctuation or missing signs as confirmed angular notation.
/// All cells are only OCR candidates. A dot's angular meaning is not inferred.
String? _numeric(String text) {
  final raw = text.trim().replaceAll('−', '-').replaceAll(RegExp(r'\s+'), '');
  if (!RegExp(r'^[+-]?[0-9]{1,3}[.,][0-9]{1,3}°?$').hasMatch(raw)) return null;
  return raw;
}

/// Conservative template for the photographed "Resumo dos dados do banco".
/// Uses detected row names and column headers, never hard-coded values or
/// absolute photo coordinates. Fails closed for missing/ambiguous anchors.
List<ReferenceRow> parseCorghiReference(
    List<OcrBox> lines, List<OcrBox> words, List<OcrBox> numberWords) {
  final front = _unique(lines.where((b) => _starts(b.text, 'Eixo dianteiro')));
  final rear = _unique(lines.where((b) => _starts(b.text, 'Eixo traseiro')));
  final result = <ReferenceRow>[];
  for (final section in ['Dianteiro', 'Traseiro']) {
    final specs = section == 'Dianteiro' ? _front : _rear;
    final heading = section == 'Dianteiro' ? front : rear;
    final end = section == 'Dianteiro' ? rear?.y : null;
    final empty = List.generate(5, (_) => const ReferenceCell([]));
    if (heading == null || (section == 'Dianteiro' && (end == null || end <= heading.y)) ||
        (section == 'Traseiro' && front != null && heading.y <= front.y)) {
      result.addAll(specs.map((s) => ReferenceRow(section, s.label, s.global, empty)));
      continue;
    }
    bool inSection(OcrBox b) => b.y > heading.y - heading.height * 1.5 &&
        (end == null || b.y < end - heading.height);
    final dados = _unique(words.where((b) => inSection(b) && _normal(b.text) == 'dado'));
    final labels = <_Spec, OcrBox>{};
    for (final spec in specs) {
      final label = _unique(lines.where((b) => inSection(b) && b.y > heading.y &&
          _starts(b.text, spec.label)));
      if (label != null) labels[spec] = label;
    }
    if (dados == null || labels.length < 3) {
      result.addAll(specs.map((s) => ReferenceRow(section, s.label, s.global, empty)));
      continue;
    }
    final tol = words.where((b) => inSection(b) && _normal(b.text) == 'tolerancia' &&
        b.x > dados.x && (b.y - dados.y).abs() <= math.max(b.height, dados.height) * 1.8)
        .toList()..sort((a, b) => a.x.compareTo(b.x));
    if (tol.length != 2) {
      result.addAll(specs.map((s) => ReferenceRow(section, s.label, s.global, empty)));
      continue;
    }
    final gap = tol[0].x - dados.x;
    final nextGap = tol[1].x - tol[0].x;
    if (gap <= dados.width || nextGap < gap * .5 || nextGap > gap * 1.5) {
      result.addAll(specs.map((s) => ReferenceRow(section, s.label, s.global, empty)));
      continue;
    }
    // Prefer actual ES/DIR headings when detected; otherwise use the
    // observed relative split of this specific template, still unconfirmed.
    final split = words.where((b) => b.y > dados.y &&
        b.y < labels.values.map((b) => b.y).reduce(math.min) &&
        (b.x - dados.x).abs() < gap * .65).toList();
    final es = _unique(split.where((b) => ['es', 'esq'].contains(_normal(b.text))));
    final dir = _unique(split.where((b) => ['dir', 'dif'].contains(_normal(b.text))));
    final leftX = es?.x ?? dados.x - gap * .27;
    final rightX = dir?.x ?? dados.x + gap * .27;
    if (!(leftX < dados.x && rightX > dados.x)) {
      result.addAll(specs.map((s) => ReferenceRow(section, s.label, s.global, empty)));
      continue;
    }
    final ys = labels.values.map((b) => b.y).toList()..sort();
    final gaps = [for (var i = 1; i < ys.length; i++) ys[i] - ys[i - 1]]..sort();
    final pitch = gaps[gaps.length ~/ 2];
    if (pitch <= 0) {
      result.addAll(specs.map((s) => ReferenceRow(section, s.label, s.global, empty)));
      continue;
    }
    final slope = (tol.last.y - dados.y) / (tol.last.x - dados.x);
    if (slope.abs() > .15) {
      result.addAll(specs.map((s) => ReferenceRow(section, s.label, s.global, empty)));
      continue;
    }
    final centers = [dados.x, leftX, rightX, tol[0].x, tol[1].x];
    for (final spec in specs) {
      final label = labels[spec];
      if (label == null) {
        result.add(ReferenceRow(section, spec.label, spec.global, empty));
        continue;
      }
      final values = <ReferenceCell>[];
      for (var c = 0; c < centers.length; c++) {
        if ((spec.global && (c == 1 || c == 2)) || (!spec.global && c == 0)) {
          values.add(const ReferenceCell([]));
          continue;
        }
        final expectedX = centers[c];
        final xTolerance = c == 1 || c == 2
            ? math.min(gap * .23, (rightX - leftX) * .44)
            : gap * .30;
        final candidates = <String>{};
        for (final word in numberWords) {
          final numeric = _numeric(word.text);
          if (numeric == null || !inSection(word)) continue;
          final expectedY = label.y + slope * (word.x - label.x);
          if ((word.x - expectedX).abs() <= xTolerance &&
              (word.y - expectedY).abs() < pitch * .43) {
            candidates.add(numeric);
          }
        }
        values.add(ReferenceCell(List.unmodifiable(candidates)));
      }
      result.add(ReferenceRow(section, spec.label, spec.global, List.unmodifiable(values)));
    }
  }
  return List.unmodifiable(result);
}
