import 'dart:math' as math;

enum OcrPass { original, blue, blueCrop, originalCrop }

/// Coordinates of an OCR line or element, in the same oriented image.
class OcrBox {
  const OcrBox(this.text, this.x, this.y, this.width, this.height,
      {this.pass, this.joinedFrom});
  final String text;
  final double x;
  final double y;
  final double width;
  final double height;
  final OcrPass? pass;
  final OcrBox? joinedFrom;
}

/// Rejoin visible punctuation split into separate OCR elements of one line.
/// Never create a sign or degree symbol from column position or expected data.
/// Keep original candidates as well; disagreements remain visible.
List<OcrBox> joinNumericPunctuation(List<OcrBox> elements) {
  final ordered = [...elements]..sort((a, b) => a.x.compareTo(b.x));
  final result = <OcrBox>[];
  bool adjacent(OcrBox a, OcrBox b) {
    final h = math.max(a.height, b.height);
    final gap = (b.x - b.width / 2) - (a.x + a.width / 2);
    return h > 0 && gap >= -h * .2 && gap <= h * .45 &&
        (a.y - b.y).abs() <= h * .65;
  }

  for (var i = 0; i < ordered.length; i++) {
    final number = ordered[i];
    final text = number.text.trim().replaceAll('−', '-');
    if (!RegExp(r'^[+-]?[0-9]{1,3}[.,][0-9]{2}°?$').hasMatch(text)) {
      continue;
    }
    var value = text;
    OcrBox first = number;
    OcrBox last = number;
    if (i > 0 && !text.startsWith('+') && !text.startsWith('-')) {
      final before = ordered[i - 1];
      final sign = before.text.trim().replaceAll('−', '-');
      if ((sign == '+' || sign == '-') && adjacent(before, number)) {
        value = sign + value;
        first = before;
      }
    }
    if (i + 1 < ordered.length && !text.endsWith('°')) {
      final after = ordered[i + 1];
      if (after.text.trim() == '°' && adjacent(number, after)) {
        value += '°';
        last = after;
      }
    }
    if (value == text) continue;
    final left = first.x - first.width / 2;
    final right = last.x + last.width / 2;
    result.add(OcrBox(value, (left + right) / 2, number.y,
      right - left, number.height, pass: number.pass, joinedFrom: number));
  }
  return result;
}

String _normal(String text) => text.toLowerCase()
    .replaceAll(RegExp(r'[áàãâä]'), 'a')
    .replaceAll(RegExp(r'[éêèë]'), 'e')
    .replaceAll(RegExp(r'[íìîï]'), 'i')
    .replaceAll(RegExp(r'[óòõôö]'), 'o')
    .replaceAll(RegExp(r'[úùûü]'), 'u')
    .replaceAll('ç', 'c')
    .replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();

/// OCR evidence kept with the candidate, including its scope in the image.
class ReferenceReading {
  const ReferenceReading(this.value, {this.pass, this.box, this.crop});
  final String value;
  final OcrPass? pass;
  final OcrBox? box;
  final FrontReadTarget? crop;
}

class ReferenceCell {
  const ReferenceCell(this.candidates, {this.readings = const []});
  final List<String> candidates;
  final List<ReferenceReading> readings;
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
      !RegExp(r'^[+-]?[0-9]{1,3}[.,][0-9]{2}°?$').hasMatch(v));
  bool get needsUnitReview => candidates.isNotEmpty &&
      !candidates.any((v) => v.endsWith('°'));

  bool hasOppositeToleranceSign(int column) {
    final value = display;
    return RegExp(r'[1-9]').hasMatch(value) &&
        ((column == 3 && value.startsWith('+')) ||
         (column == 4 && value.startsWith('-')));
  }

  bool needsReview(int column) => conflict || needsSignReview ||
      needsFormatReview || needsUnitReview || hasOppositeToleranceSign(column);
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

/// A merged pair may be split only if the bounding box spans the two
/// independently located left/right columns. Never infer a missing digit,
/// sign or degree symbol. Other candidates remain available for comparison.
List<String>? splitReferencePair(OcrBox box, double left, double right) {
  final gap = right - left;
  if (gap <= 0 || box.width <= 0) return null;
  final midpoint = (left + right) / 2;
  final edgeLeft = box.x - box.width / 2;
  final edgeRight = box.x + box.width / 2;
  if ((box.x - midpoint).abs() > gap * .22 ||
      box.width < gap || box.width > gap * 2.2 ||
      edgeLeft > left || edgeRight < right) {
    return null;
  }
  final raw = box.text.trim().replaceAll('−', '-');
  final match = RegExp(
    r'^([+-]?[0-9]{1,3}[.,][0-9]{2}°?)(?:\s+([+-]?[0-9]{1,3}[.,][0-9]{2}°?)|\s*([+-][0-9]{1,3}[.,][0-9]{2}°?))$',
  ).firstMatch(raw);
  if (match == null) return null;
  return [match.group(1)!, (match.group(2) ?? match.group(3))!];
}

/// A bounded crop in the original prepared image, with an explicit row/cell target.
class FrontReadTarget {
  const FrontReadTarget(this.label, this.column, this.x, this.y, this.width, this.height);
  final String label;
  final int column;
  final double x;
  final double y;
  final double width;
  final double height;
}

const frontPriorityLabels = {
  'Convergência total', 'Semi-convergência', 'Cambagem', 'Ângulo de avanço',
};

/// Accept only one complete, explicitly signed token, not a row of numbers.
String? frontCropCandidate(String raw) {
  final text = raw.trim().replaceAll('−', '-');
  if (!RegExp(r'^[+-][0-9]{1,3}[.,][0-9]{2}°?$').hasMatch(text)) return null;
  return text;
}

/// Re-read only still-uncertain priority cells, retaining their original
/// geometry. Missing readings come first; resolved cells are not touched.
List<FrontReadTarget> alternateFrontTargets(
    List<ReferenceRow> rows, List<FrontReadTarget> targets, {int limit = 8}) {
  final missing = <FrontReadTarget>[];
  final uncertain = <FrontReadTarget>[];
  final front = {for (final row in rows.where((r) => r.axle == 'Dianteiro'))
    row.label: row};
  for (final target in targets) {
    final row = front[target.label];
    final c = target.column;
    if (row == null || !frontPriorityLabels.contains(row.label) ||
        c < 0 || c >= row.cells.length ||
        (row.global ? (c == 1 || c == 2) : c == 0)) {
      continue;
    }
    final cell = row.cells[c];
    if (cell.candidates.isEmpty) {
      missing.add(target);
    } else if (cell.needsReview(c)) {
      uncertain.add(target);
    }
  }
  return List.unmodifiable([...missing, ...uncertain].take(math.max(0, limit)));
}

/// Never discard an independent reading, even if a crop appears clearer.
List<ReferenceRow> mergeFrontReadings(
    List<ReferenceRow> rows, Map<FrontReadTarget, String> readings,
    {OcrPass? pass}) {
  return List.unmodifiable(rows.map((row) {
    if (row.axle != 'Dianteiro') return row;
    final cells = [...row.cells];
    for (final entry in readings.entries) {
      final target = entry.key;
      final candidate = frontCropCandidate(entry.value);
      if (target.label != row.label || !frontPriorityLabels.contains(row.label) ||
          candidate == null || target.column < 0 || target.column >= cells.length ||
          (row.global ? (target.column == 1 || target.column == 2) : target.column == 0)) {
        continue;
      }
      final previous = cells[target.column];
      cells[target.column] = ReferenceCell(
        List.unmodifiable({...previous.candidates, candidate}),
        readings: List.unmodifiable([
          ...previous.readings,
          ReferenceReading(candidate, pass: pass, crop: target),
        ]),
      );
    }
    return ReferenceRow(row.axle, row.label, row.global, List.unmodifiable(cells));
  }));
}

/// Conservative template for the photographed "Resumo dos dados do banco".
/// Uses detected row names and column headers, never hard-coded values or
/// absolute photo coordinates. Fails closed for missing/ambiguous anchors.
List<ReferenceRow> parseCorghiReference(
    List<OcrBox> lines, List<OcrBox> words, List<OcrBox> numberWords,
    {Map<String, String>? diagnostics, List<FrontReadTarget>? frontTargets}) {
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
    final rowSlope = slope;
    final columnCenters = centers;
    for (final spec in specs) {
      final label = labels[spec];
      if (label == null) {
        result.add(ReferenceRow(section, spec.label, spec.global, empty));
        continue;
      }
      final rowY = label.y - rowSlope * label.x;
      final nearbyRows = [
        for (final other in labels.values)
          if (!identical(other, label)) other.y - rowSlope * other.x,
      ];
      final nearestRow = nearbyRows.map((y) => (y - rowY).abs()).reduce(math.min);
      final rowPitch = math.min(pitch, nearestRow);
      final yTolerance = math.min(pitch * .43, nearestRow * .49);
      final values = <ReferenceCell>[];
      final columns = [if (spec.global) 0 else ...[1, 2], 3, 4];
      for (var c = 0; c < centers.length; c++) {
        if (!columns.contains(c)) {
          values.add(const ReferenceCell([]));
          continue;
        }
        final expectedX = centers[c];
        final maxXTolerance = c == 1 || c == 2
            ? math.min(gap * .23, (centers[2] - centers[1]) * .44)
            : gap * .30;
        final nearestColumn = columns.where((other) => other != c)
            .map((other) => (columnCenters[other] - expectedX).abs())
            .reduce(math.min);
        final xTolerance = math.min(maxXTolerance, nearestColumn * .49);
        final readings = <ReferenceReading>[];
        for (final word in numberWords) {
          if (!inSection(word)) continue;
          final projectedY = word.y - rowSlope * word.x;
          if ((projectedY - rowY).abs() >= yTolerance) continue;
          final spansAnotherRow = nearbyRows.any((y) =>
              (y - projectedY).abs() <= word.height / 2);
          if (spansAnotherRow) continue;
          if (!spec.global && (c == 1 || c == 2) &&
              (word.x - columnCenters[3]).abs() > word.width / 2 &&
              (word.x - columnCenters[4]).abs() > word.width / 2) {
            final pair = splitReferencePair(word, centers[1], centers[2]);
            if (pair != null) {
              readings.add(ReferenceReading(pair[c - 1], pass: word.pass, box: word));
              continue;
            }
          }
          // A single numeric box must not cover an adjacent applicable column.
          final spansAnotherColumn = columns.any((other) => other != c &&
              (word.x - columnCenters[other]).abs() <= word.width / 2);
          if (spansAnotherColumn) continue;
          final numeric = _numeric(word.text);
          if (numeric == null) continue;
          if ((word.x - expectedX).abs() <= xTolerance) {
            readings.add(ReferenceReading(numeric, pass: word.pass, box: word));
          }
        }
        // A joined token supersedes only the exact element it completed in
        // this cell. Independently read tokens still take part in comparison.
        final completed = readings.map((reading) => reading.box?.joinedFrom)
            .whereType<OcrBox>().toSet();
        final cell = ReferenceCell(
          List.unmodifiable({
            for (final reading in readings)
              if (!completed.contains(reading.box)) reading.value,
          }),
          readings: List.unmodifiable(readings),
        );
        values.add(cell);
        if (section == 'Dianteiro' && frontTargets != null &&
            frontPriorityLabels.contains(spec.label) &&
            (cell.candidates.isEmpty || cell.needsReview(c))) {
          // Limit the crop to this row and column; do not extend into neighbours.
          final maxHalfWidth = c == 1 || c == 2
              ? math.min(gap * .29, (centers[2] - centers[1]) * .44)
              : gap * .35;
          final halfWidth = math.min(maxHalfWidth, nearestColumn * .49);
          if (rowPitch >= 8 && halfWidth >= 8) {
            frontTargets.add(FrontReadTarget(spec.label, c, expectedX,
              label.y + slope * (expectedX - label.x), halfWidth * 2, rowPitch * .84));
          }
        }
      }
      result.add(ReferenceRow(section, spec.label, spec.global, List.unmodifiable(values)));
    }
  }
  return List.unmodifiable(result);
}
