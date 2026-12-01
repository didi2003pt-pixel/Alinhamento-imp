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
  const ReferenceCell(this.candidates, {this.readings = const [], this.ink});
  final List<String> candidates;
  final List<ReferenceReading> readings;

  /// Fraction of the cell area covered by blue screen text, measured on the
  /// photograph. Null when the cell geometry could not be measured.
  final double? ink;

  /// Calibrated on the reference photograph: 42 filled cells measured
  /// 22–35 % and 10 empty cells 0.00 %. The threshold leaves a 7x margin.
  static const inkThreshold = .03;

  ReferenceCell withInk(double? value) =>
      ReferenceCell(candidates, readings: readings, ink: value);

  /// Physical evidence about the source cell, independent of OCR.
  bool? get hasInk => ink == null ? null : ink! >= inkThreshold;

  /// Empty in the photograph, not a recognition failure.
  bool get emptyAtSource => candidates.isEmpty && hasInk == false;

  /// A value attributed to a cell without visible text is an association
  /// error, never a reading.
  bool get inkContradiction => candidates.isNotEmpty && hasInk == false;

  static final _twoDecimals = RegExp(r'^[+-]?[0-9]{1,3}[.,][0-9]{2}°?$');
  static final _glyphAsDigit = RegExp(r'^([+-]?[0-9]{1,3}[.,][0-9]{2})[09]$');

  static String _magnitude(String value) {
    final parts = value.replaceAll(RegExp(r'[+\-°]'), '').replaceAll(',', '.').split('.');
    return '${int.tryParse(parts.first) ?? parts.first}.${parts.last}';
  }

  static bool _zero(String value) =>
      value.replaceAll(RegExp(r'[^0-9]'), '').split('').every((digit) => digit == '0');

  static String _sign(String value) =>
      value.startsWith('-') ? '-' : value.startsWith('+') ? '+' : '';

  /// ML Kit repeatedly returned the trailing degree glyph as a third decimal
  /// 9 or 0 (+13.139, 00.109, 00.009, +00.320 in recorded device reads).
  /// Such a reading is a typographic variant only when an independent
  /// two-decimal reading has exactly the same digits. It is never accepted
  /// alone and never adds a degree symbol; its own sign still counts.
  String? _corroboratedGlyph(String value) {
    final base = _glyphAsDigit.firstMatch(value)?.group(1);
    if (base == null) return null;
    final magnitude = _magnitude(base);
    return candidates.any((other) => _twoDecimals.hasMatch(other) &&
        _magnitude(other) == magnitude) ? base : null;
  }

  String _value(String candidate) => _corroboratedGlyph(candidate) ?? candidate;

  Iterable<String> get _wellFormedEvidence =>
      candidates.where((v) => _corroboratedGlyph(v) == null);

  // Compare the visible notation, not a converted angular value.
  bool get conflict {
    if (candidates.map((v) => _magnitude(_value(v))).toSet().length > 1) return true;
    final signs = candidates.where((v) => !_zero(_value(v))).map(_sign)
        .where((sign) => sign.isNotEmpty).toSet();
    return signs.length > 1;
  }

  String get display {
    if (candidates.isEmpty) return '—';
    if (conflict) return 'Conflito';
    final ordered = [..._wellFormedEvidence]..sort((a, b) {
      int score(String v) => (_sign(v).isNotEmpty ? 2 : 0) + (v.endsWith('°') ? 1 : 0);
      return score(b).compareTo(score(a));
    });
    return ordered.first;
  }

  /// Distinct OCR passes that explicitly read [sign] in this cell.
  int signSupport(String sign) => {
    for (final reading in readings)
      if (reading.pass != null && candidates.contains(reading.value) &&
          !_zero(_value(reading.value)) && _sign(reading.value) == sign)
        reading.pass,
  }.length;

  /// A dropped sign is not evidence against a sign another pass saw: thin
  /// glyphs are lost far more often than invented. An unsigned reading is
  /// tolerated only when two independent passes read the same explicit sign.
  bool get needsSignReview {
    final nonzero = candidates.where((v) => !_zero(_value(v))).toList();
    if (!nonzero.any((v) => _sign(v).isEmpty)) return false;
    final explicit = nonzero.map(_sign).where((s) => s.isNotEmpty).toSet();
    if (explicit.length != 1) return true;
    return signSupport(explicit.single) < 2;
  }

  bool get needsFormatReview =>
      _wellFormedEvidence.any((v) => !_twoDecimals.hasMatch(v));
  bool get needsUnitReview => candidates.isNotEmpty &&
      !candidates.any((v) => v.endsWith('°'));

  bool hasOppositeToleranceSign(int column) {
    final value = display;
    return RegExp(r'[1-9]').hasMatch(value) &&
        ((column == 3 && value.startsWith('+')) ||
         (column == 4 && value.startsWith('-')));
  }

  bool needsReview(int column) => conflict || needsSignReview ||
      needsFormatReview || needsUnitReview || hasOppositeToleranceSign(column) ||
      inkContradiction;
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

/// A bounded cell rectangle in the prepared image, with its row and column.
/// Used to measure ink and to crop one cell for a targeted re-read.
class FrontReadTarget {
  const FrontReadTarget(this.label, this.column, this.x, this.y, this.width, this.height,
      {this.axle = 'Dianteiro'});
  final String axle;
  final String label;
  final int column;
  final double x;
  final double y;
  final double width;
  final double height;

  String get key => '$axle|$label|$column';
}

const frontPriorityLabels = {
  'Convergência total', 'Semi-convergência', 'Cambagem', 'Ângulo de avanço',
};

bool _applicable(ReferenceRow row, int column) =>
    column >= 0 && column < row.cells.length &&
    (row.global ? !(column == 1 || column == 2) : column != 0);

/// Accept only one complete, explicitly signed token, not a row of numbers.
/// A third decimal 9/0 in the degree position is kept as a typographic
/// variant; it only counts when an independent reading has the same digits.
String? cropCandidate(String raw) {
  final text = raw.trim().replaceAll('−', '-');
  if (!RegExp(r'^[+-][0-9]{1,3}[.,][0-9]{2}(°|[09])?$').hasMatch(text)) return null;
  return text;
}

/// 0: front priority, 1: other front rows, 2: rear axle. Operational
/// priority only; the rear axle is read with the same rules.
int rereadTier(FrontReadTarget target) => target.axle != 'Dianteiro'
    ? 2 : frontPriorityLabels.contains(target.label) ? 0 : 1;

/// Choose cells worth a targeted re-read: unread cells with visible text
/// (or unmeasured ink), then uncertain readings, by operational priority.
/// Cells proven empty in the photograph and clear readings are skipped.
List<FrontReadTarget> selectRereadTargets(
    List<ReferenceRow> rows, List<FrontReadTarget> targets, {int limit = 20}) {
  final byKey = {for (final row in rows) '${row.axle}|${row.label}': row};
  final ranked = <(int, int, int, FrontReadTarget)>[];
  for (var i = 0; i < targets.length; i++) {
    final target = targets[i];
    final row = byKey['${target.axle}|${target.label}'];
    if (row == null || !_applicable(row, target.column)) continue;
    final cell = row.cells[target.column];
    if (cell.emptyAtSource) continue;
    final missing = cell.candidates.isEmpty;
    if (!missing && !cell.needsReview(target.column)) continue;
    ranked.add((rereadTier(target), missing ? 0 : 1, i, target));
  }
  ranked.sort((a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1)
      : a.$2 != b.$2 ? a.$2.compareTo(b.$2) : a.$3.compareTo(b.$3));
  return List.unmodifiable(ranked.take(math.max(0, limit)).map((e) => e.$4));
}

/// Re-read only cells that are still missing or uncertain, keeping the
/// given order with missing readings first. Resolved cells are not touched.
List<FrontReadTarget> remainingRereadTargets(
    List<ReferenceRow> rows, List<FrontReadTarget> targets, {int limit = 10}) {
  final byKey = {for (final row in rows) '${row.axle}|${row.label}': row};
  final missing = <FrontReadTarget>[];
  final uncertain = <FrontReadTarget>[];
  for (final target in targets) {
    final row = byKey['${target.axle}|${target.label}'];
    if (row == null || !_applicable(row, target.column)) continue;
    final cell = row.cells[target.column];
    if (cell.emptyAtSource) continue;
    if (cell.candidates.isEmpty) {
      missing.add(target);
    } else if (cell.needsReview(target.column)) {
      uncertain.add(target);
    }
  }
  return List.unmodifiable([...missing, ...uncertain].take(math.max(0, limit)));
}

/// Attach measured ink to the matching cells. Ink never creates a value.
List<ReferenceRow> annotateInk(List<ReferenceRow> rows,
    List<FrontReadTarget> targets, List<double?> ink) {
  final measured = <String, double>{};
  for (var i = 0; i < targets.length && i < ink.length; i++) {
    final value = ink[i];
    if (value != null) measured[targets[i].key] = value;
  }
  return List.unmodifiable(rows.map((row) => ReferenceRow(row.axle, row.label,
    row.global, List.unmodifiable([
      for (var c = 0; c < row.cells.length; c++)
        measured.containsKey('${row.axle}|${row.label}|$c')
            ? row.cells[c].withInk(measured['${row.axle}|${row.label}|$c'])
            : row.cells[c],
    ]))));
}

/// Never discard an independent reading, even if a crop appears clearer.
List<ReferenceRow> mergeCellReadings(
    List<ReferenceRow> rows, Map<FrontReadTarget, String> readings,
    {OcrPass? pass}) {
  return List.unmodifiable(rows.map((row) {
    final cells = [...row.cells];
    var changed = false;
    for (final entry in readings.entries) {
      final target = entry.key;
      final candidate = cropCandidate(entry.value);
      if (target.axle != row.axle || target.label != row.label ||
          candidate == null || !_applicable(row, target.column)) {
        continue;
      }
      final previous = cells[target.column];
      cells[target.column] = ReferenceCell(
        List.unmodifiable({...previous.candidates, candidate}),
        readings: List.unmodifiable([
          ...previous.readings,
          ReferenceReading(candidate, pass: pass, crop: target),
        ]),
        ink: previous.ink,
      );
      changed = true;
    }
    return changed
        ? ReferenceRow(row.axle, row.label, row.global, List.unmodifiable(cells))
        : row;
  }));
}

/// Conservative template for the photographed "Resumo dos dados do banco".
/// Uses detected row names and column headers, never hard-coded values or
/// absolute photo coordinates. Fails closed for missing/ambiguous anchors.
List<ReferenceRow> parseCorghiReference(
    List<OcrBox> lines, List<OcrBox> words, List<OcrBox> numberWords,
    {Map<String, String>? diagnostics, List<FrontReadTarget>? cellTargets}) {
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
        if (cellTargets != null && !reused) {
          // Every applicable cell of a recognised row gets a bounded
          // rectangle for ink measurement; selection for re-reading is
          // separate. Limit it to this row and column, never neighbours.
          // Columns estimated from the other axle are not physical
          // evidence: an empty measurement there could be a misplaced
          // rectangle, so no cell of that axle is measured or re-read.
          final maxHalfWidth = c == 1 || c == 2
              ? math.min(gap * .29, (centers[2] - centers[1]) * .44)
              : gap * .35;
          final halfWidth = math.min(maxHalfWidth, nearestColumn * .49);
          if (rowPitch >= 8 && halfWidth >= 8) {
            cellTargets.add(FrontReadTarget(spec.label, c, expectedX,
              label.y + slope * (expectedX - label.x), halfWidth * 2, rowPitch * .84,
              axle: section));
          }
        }
      }
      result.add(ReferenceRow(section, spec.label, spec.global, List.unmodifiable(values)));
    }
  }
  return List.unmodifiable(result);
}
