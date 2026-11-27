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
  static String _magnitude(String value) {
    final parts = value.replaceAll(RegExp(r'[+\-°]'), '').replaceAll(',', '.').split('.');
    return '${int.tryParse(parts.first) ?? parts.first}.${parts.last}';
  }

  static bool _zero(String value) =>
      value.replaceAll(RegExp(r'[^0-9]'), '').split('').every((digit) => digit == '0');

  static String _sign(String value) =>
      value.startsWith('-') ? '-' : value.startsWith('+') ? '+' : '';

  // Compare the visible notation, not a converted angular value.
  bool get conflict {
    if (candidates.map(_magnitude).toSet().length > 1) return true;
    final signs = candidates.where((v) => !_zero(v)).map(_sign)
        .where((sign) => sign.isNotEmpty).toSet();
    return signs.length > 1;
  }

  String get display {
    if (candidates.isEmpty) return '—';
    if (conflict) return 'Conflito';
    final ordered = [...candidates]..sort((a, b) {
      int score(String v) => (_sign(v).isNotEmpty ? 2 : 0) + (v.endsWith('°') ? 1 : 0);
      return score(b).compareTo(score(a));
    });
    return ordered.first;
  }

  bool get needsSignReview => candidates.any((v) => !_zero(v) && _sign(v).isEmpty);
  bool get needsFormatReview => candidates.any((v) =>
      !RegExp(r'^[+-]?[0-9]{1,3}[.,][0-9]{2}°?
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
    List<OcrBox> lines, List<OcrBox> words, List<OcrBox> numberWords,
    {Map<String, String>? diagnostics}) {
  final front = _unique(lines.where((b) => _starts(b.text, 'Eixo dianteiro')));
  final rear = _unique(lines.where((b) => _starts(b.text, 'Eixo traseiro')));
  final result = <ReferenceRow>[];
  List<double>? frontCenters;
  double? frontGap;
  double? frontSlope;
  final frontLabels = <String, OcrBox>{};
  for (final section in ['Dianteiro', 'Traseiro']) {
    final specs = section == 'Dianteiro' ? _front : _rear;
    final heading = section == 'Dianteiro' ? front : rear;
    final end = section == 'Dianteiro' ? rear?.y : null;
    final empty = List.generate(5, (_) => const ReferenceCell([]));
    if (heading == null || (section == 'Dianteiro' && (end == null || end <= heading.y)) ||
        (section == 'Traseiro' && front != null && heading.y <= front.y)) {
      diagnostics?[section] = 'Cabeçalho do eixo não identificado ou ambíguo.';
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
    if (labels.length < 2) {
      diagnostics?[section] = 'Linhas reconhecidas insuficientes: ${labels.length}/${specs.length}.';
      result.addAll(specs.map((s) => ReferenceRow(section, s.label, s.global, empty)));
      continue;
    }
    List<double>? centers;
    double? gap;
    double? slope;
    if (dados != null) {
      final tol = words.where((b) => inSection(b) && _normal(b.text) == 'tolerancia' &&
          b.x > dados.x && (b.y - dados.y).abs() <= math.max(b.height, dados.height) * 1.8)
          .toList()..sort((a, b) => a.x.compareTo(b.x));
      if (tol.length == 2) {
        final g = tol[0].x - dados.x;
        final nextGap = tol[1].x - tol[0].x;
        if (g > dados.width && nextGap >= g * .5 && nextGap <= g * 1.5) {
          final split = words.where((b) => b.y > dados.y &&
              b.y < labels.values.map((b) => b.y).reduce(math.min) &&
              (b.x - dados.x).abs() < g * .65).toList();
          final es = _unique(split.where((b) => ['es', 'esq'].contains(_normal(b.text))));
          final dir = _unique(split.where((b) => ['dir', 'dif'].contains(_normal(b.text))));
          final leftX = es?.x ?? dados.x - g * .27;
          final rightX = dir?.x ?? dados.x + g * .27;
          final sl = (tol.last.y - dados.y) / (tol.last.x - dados.x);
          if (leftX < dados.x && rightX > dados.x && sl.abs() <= .15) {
            centers = [dados.x, leftX, rightX, tol[0].x, tol[1].x];
            gap = g;
            slope = sl;
          }
        }
      }
    }
    var reused = false;
    if (centers == null && section == 'Traseiro' &&
        frontCenters != null && frontGap != null && frontSlope != null) {
      // The reference template has the same five columns in both axles.
      // Reuse front geometry only with independently recognized rear labels
      // and a bounded horizontal shift. This is candidate extraction, not approval.
      final offsets = <double>[];
      for (final entry in labels.entries) {
        final previous = frontLabels[entry.key.label];
        if (previous != null) {
          offsets.add((entry.value.x - entry.value.width / 2) -
              (previous.x - previous.width / 2));
        }
      }
      offsets.sort();
      final g = frontGap;
      if (offsets.length >= 2 && offsets.last - offsets.first <= g * .25) {
        final shift = dados == null ? offsets[offsets.length ~/ 2] : dados.x - frontCenters[0];
        if (shift.abs() <= g * .5) {
          centers = frontCenters.map((x) => x + shift).toList();
          gap = g;
          slope = frontSlope;
          reused = true;
        }
      }
    }
    if (centers == null || gap == null || slope == null) {
      diagnostics?[section] = 'Colunas não identificadas; ${labels.length}/${specs.length} linhas reconhecidas.';
      result.addAll(specs.map((s) => ReferenceRow(section, s.label, s.global, empty)));
      continue;
    }
    if (section == 'Dianteiro') {
      frontCenters = centers;
      frontGap = gap;
      frontSlope = slope;
      for (final entry in labels.entries) {
        frontLabels[entry.key.label] = entry.value;
      }
    }
    diagnostics?[section] = reused
        ? 'Colunas estimadas a partir do eixo dianteiro. Rever todas as células.'
        : 'Colunas detetadas; ${labels.length}/${specs.length} linhas reconhecidas.';
    final ys = labels.values.map((b) => b.y).toList()..sort();
    final gaps = [for (var i = 1; i < ys.length; i++) ys[i] - ys[i - 1]]..sort();
    final pitch = gaps[gaps.length ~/ 2];
    if (pitch <= 0) {
      result.addAll(specs.map((s) => ReferenceRow(section, s.label, s.global, empty)));
      continue;
    }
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
            ? math.min(gap * .23, (centers[2] - centers[1]) * .44)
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
).hasMatch(v));
  bool get needsUnitReview => candidates.isNotEmpty &&
      !candidates.any((v) => v.endsWith('°'));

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
