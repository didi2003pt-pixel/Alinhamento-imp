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

/// Fold Latin diacritics so OCR variants of a label compare equal
/// ("Dif. ångulo", "|Āngulo de impulso" in a recorded device read).
/// Punctuation and stray marks become spaces; letters are never guessed.
String _normal(String text) => text.toLowerCase()
    .replaceAll(RegExp(r'[àáâãäåāăą]'), 'a')
    .replaceAll(RegExp(r'[èéêëēĕėęě]'), 'e')
    .replaceAll(RegExp(r'[ìíîïĩīĭįı]'), 'i')
    .replaceAll(RegExp(r'[òóôõöøōŏő]'), 'o')
    .replaceAll(RegExp(r'[ùúûüũūŭůűų]'), 'u')
    .replaceAll(RegExp(r'[çćĉċč]'), 'c')
    .replaceAll('ñ', 'n')
    .replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();

/// Normalise one numeric OCR token. Glyph confusions recorded on the device
/// are classified, never guessed:
/// - a bullet, asterisk or middle dot in the sign position (•34.10, *00.10)
///   is a glyph that is neither + nor −: the value stays unsigned;
/// - a ring letter or bullet after exactly two decimals (-01.00o, 00.00•) is
///   a degree-like glyph: the magnitude is unambiguous, the unit is not
///   explicit, so it is dropped rather than turned into °;
/// - a third decimal 9/0 is kept as read (see ReferenceCell._corroboratedGlyph).
/// Letters inside the digits (-O0.50) are never turned into digits.
String? normaliseNumericToken(String text) {
  var raw = text.trim().replaceAll('−', '-').replaceAll(RegExp(r'\s+'), '');
  raw = raw.replaceFirst(RegExp(r'^[•*·]'), '');
  final ring = RegExp(r'^([+-]?[0-9]{1,3}[.,][0-9]{2})[oOº•]$').firstMatch(raw);
  if (ring != null) raw = ring.group(1)!;
  if (!RegExp(r'^[+-]?[0-9]{1,3}[.,][0-9]{1,3}°?$').hasMatch(raw)) return null;
  return raw;
}

/// OCR evidence kept with the candidate, including its scope in the image.
class ReferenceReading {
  const ReferenceReading(this.value, {this.pass, this.box, this.crop, this.raw});
  final String value;
  final OcrPass? pass;
  final OcrBox? box;
  final FrontReadTarget? crop;

  /// Token exactly as returned by the engine, when normalisation changed it.
  final String? raw;
}

/// Physical evidence about a source cell, measured on the photograph.
enum InkEvidence { text, empty, undetermined }

class ReferenceCell {
  const ReferenceCell(this.candidates,
      {this.readings = const [], this.ink, this.glare, this.screenUnit});
  final List<String> candidates;
  final List<ReferenceReading> readings;

  /// Fraction of the cell area covered by blue screen text. Null when the
  /// cell geometry was not measured.
  final double? ink;

  /// Fraction of near-white pixels (reflection) in the cell. Null when not
  /// measured (traces recorded before glare was measured).
  final double? glare;

  /// Unit established for the whole screen, never read in this cell.
  final String? screenUnit;

  /// Reference photograph: 42 filled cells 25.5–51 %, 10 empty cells 0.00 %,
  /// worst reflection 13.6 % near-white pixels with text still measurable.
  /// Values between the bounds are undetermined, never called empty.
  static const inkEmptyBelow = .005;
  static const inkTextFrom = .05;
  static const glareLimit = .35;

  ReferenceCell _copy({double? ink, double? glare, String? screenUnit}) =>
      ReferenceCell(candidates, readings: readings, ink: ink ?? this.ink,
        glare: glare ?? this.glare, screenUnit: screenUnit ?? this.screenUnit);

  ReferenceCell withInk(double? value, {double? glare}) =>
      ReferenceCell(candidates, readings: readings, ink: value, glare: glare,
        screenUnit: screenUnit);

  ReferenceCell withScreenUnit(String? unit) => _copy(screenUnit: unit);

  InkEvidence? get inkEvidence {
    final value = ink;
    if (value == null) return null;
    if (value >= inkTextFrom) return InkEvidence.text;
    if (value < inkEmptyBelow && (glare ?? 0) <= glareLimit) return InkEvidence.empty;
    return InkEvidence.undetermined;
  }

  /// True: text visible. False: proven empty. Null: unknown.
  bool? get hasInk => switch (inkEvidence) {
    InkEvidence.text => true,
    InkEvidence.empty => false,
    _ => null,
  };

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

  Set<OcrPass?> _passesOf(String value) =>
      {for (final r in readings) if (r.value == value) r.pass};

  /// ML Kit returned the trailing degree glyph as a third decimal 9 or 0
  /// (+13.139, +43.109, 00.009, +00.320 in recorded device reads). Such a
  /// reading is a typographic variant only when a two-decimal reading of
  /// exactly the same digits comes from a different pass. Passes over the
  /// same photograph are correlated evidence, not independent observations;
  /// a second pass only rules out a single-pass artefact. Never accepted
  /// alone; never adds a degree symbol; its own sign still counts.
  String? _corroboratedGlyph(String value) {
    final base = _glyphAsDigit.firstMatch(value)?.group(1);
    if (base == null) return null;
    final magnitude = _magnitude(base);
    final own = _passesOf(value);
    for (final other in candidates) {
      if (!_twoDecimals.hasMatch(other) || _magnitude(other) != magnitude) continue;
      // Without provenance (constructed cells) the candidates are distinct reads.
      if (readings.isEmpty) return base;
      if (_passesOf(other).any((pass) => pass == null || !own.contains(pass))) return base;
    }
    return null;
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

  bool get _explicitDegree => candidates.any((v) => v.endsWith('°'));

  /// True when the shown ° comes from the screen, not from this cell.
  bool get unitFromScreen => candidates.isNotEmpty && !_explicitDegree &&
      screenUnit != null && !needsFormatReview && !conflict;

  /// Assembled from components that were each read in this cell: the
  /// explicit sign (any reading), the agreed digits and the degree glyph
  /// (any reading, or the screen unit). Nothing is taken from another cell
  /// except a unit established for the whole screen.
  String get display {
    if (candidates.isEmpty) return '—';
    if (conflict) return 'Conflito';
    final evidence = [..._wellFormedEvidence];
    if (evidence.any((v) => !_twoDecimals.hasMatch(v))) {
      return evidence.firstWhere((v) => !_twoDecimals.hasMatch(v));
    }
    final digits = evidence
        .map((v) => v.replaceAll(RegExp(r'[+\-°]'), ''))
        .reduce((a, b) => b.length > a.length ? b : a);
    final signs = candidates.map(_sign).where((s) => s.isNotEmpty).toSet();
    final sign = signs.length == 1 ? signs.single : '';
    final unit = _explicitDegree ? '°' : (screenUnit ?? '');
    return '$sign$digits$unit';
  }

  /// Distinct OCR passes that explicitly read [sign] in this cell.
  int signSupport(String sign) => {
    for (final reading in readings)
      if (reading.pass != null && candidates.contains(reading.value) &&
          !_zero(_value(reading.value)) && _sign(reading.value) == sign)
        reading.pass,
  }.length;

  /// A dropped sign is not evidence against a sign another pass saw: thin
  /// glyphs are lost far more often than invented (recorded reads lose the
  /// small "+" or return it as • or *). The minus glyph is a subset of the
  /// plus glyph: a "+" whose short vertical stroke is lost reads as "-",
  /// while a "-" cannot gain one. An explicit "+" therefore certifies itself;
  /// an explicit "-" next to an unsigned reading of the same cell needs a
  /// second, distinct pass. Opposite explicit signs are a conflict.
  bool get needsSignReview {
    final nonzero = candidates.where((v) => !_zero(_value(v))).toList();
    if (!nonzero.any((v) => _sign(v).isEmpty)) return false;
    final explicit = nonzero.map(_sign).where((s) => s.isNotEmpty).toSet();
    if (explicit.length != 1) return true;
    return explicit.single == '-' && signSupport('-') < 2;
  }

  /// The visible notation is not fully read: no explicit sign or no degree
  /// glyph in any reading. Not a doubt about the value, but worth a re-read
  /// when the budget allows, after missing and doubtful cells.
  bool get notationIncomplete => candidates.isNotEmpty &&
      (!candidates.any((v) => _sign(v).isNotEmpty) || !_explicitDegree);

  bool get needsFormatReview =>
      _wellFormedEvidence.any((v) => !_twoDecimals.hasMatch(v));
  bool get needsUnitReview => candidates.isNotEmpty && !_explicitDegree &&
      screenUnit == null;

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

/// True for an axle heading or a parameter label of the reference table.
bool isReferenceTableLabel(String text) =>
    _starts(text, 'Eixo dianteiro') || _starts(text, 'Eixo traseiro') ||
    [..._front, ..._rear].any((spec) => _starts(text, spec.label));

OcrBox? _unique(Iterable<OcrBox> boxes) {
  final list = boxes.toList();
  return list.length == 1 ? list.single : null;
}

/// Do not treat punctuation or missing signs as confirmed angular notation.
/// All cells are only OCR candidates. A dot's angular meaning is not inferred.
String? _numeric(String text) => normaliseNumericToken(text);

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

/// One complete token only, never a row of numbers, normalised like the
/// whole-image tokens. An unsigned token adds digit and unit evidence but
/// never sign evidence. A third decimal is kept only as 9/0, the observed
/// degree-glyph confusion, and counts only when corroborated.
String? cropCandidate(String raw) {
  final token = normaliseNumericToken(raw);
  if (token == null ||
      !RegExp(r'^[+-]?[0-9]{1,3}[.,][0-9]{2}(°|[09])?$').hasMatch(token)) {
    return null;
  }
  return token;
}

/// 0: front priority, 1: other front rows, 2: rear axle. Operational
/// priority only; the rear axle is read with the same rules.
int rereadTier(FrontReadTarget target) => target.axle != 'Dianteiro'
    ? 2 : frontPriorityLabels.contains(target.label) ? 0 : 1;

/// 0: unread, 1: doubtful, 2: notation incomplete, null: nothing to gain.
int? _rereadNeed(ReferenceRow row, int column) {
  final cell = row.cells[column];
  if (cell.emptyAtSource) return null;
  if (cell.candidates.isEmpty) return 0;
  if (cell.needsReview(column)) return 1;
  if (cell.notationIncomplete) return 2;
  return null;
}

/// Choose cells worth a targeted re-read. Unread cells with visible text (or
/// unmeasured ink) and doubtful readings come first, by operational priority
/// (front priority, other front, rear); cells whose notation is only
/// incomplete follow. Proven-empty and complete clear cells are skipped.
List<FrontReadTarget> selectRereadTargets(
    List<ReferenceRow> rows, List<FrontReadTarget> targets, {int limit = 20}) {
  final byKey = {for (final row in rows) '${row.axle}|${row.label}': row};
  final ranked = <(int, int, int, int, FrontReadTarget)>[];
  for (var i = 0; i < targets.length; i++) {
    final target = targets[i];
    final row = byKey['${target.axle}|${target.label}'];
    if (row == null || !_applicable(row, target.column)) continue;
    final need = _rereadNeed(row, target.column);
    if (need == null) continue;
    ranked.add((need == 2 ? 1 : 0, rereadTier(target), need, i, target));
  }
  ranked.sort((a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1)
      : a.$2 != b.$2 ? a.$2.compareTo(b.$2)
      : a.$3 != b.$3 ? a.$3.compareTo(b.$3) : a.$4.compareTo(b.$4));
  return List.unmodifiable(ranked.take(math.max(0, limit)).map((e) => e.$5));
}

/// Re-read only cells that are still missing, doubtful or incomplete, in
/// that order, keeping the given order inside each group.
List<FrontReadTarget> remainingRereadTargets(
    List<ReferenceRow> rows, List<FrontReadTarget> targets, {int limit = 10}) {
  final byKey = {for (final row in rows) '${row.axle}|${row.label}': row};
  final groups = [<FrontReadTarget>[], <FrontReadTarget>[], <FrontReadTarget>[]];
  for (final target in targets) {
    final row = byKey['${target.axle}|${target.label}'];
    if (row == null || !_applicable(row, target.column)) continue;
    final need = _rereadNeed(row, target.column);
    if (need != null) groups[need].add(target);
  }
  return List.unmodifiable(groups.expand((g) => g).take(math.max(0, limit)));
}

/// Attach measured ink (and reflection, when measured) to the matching
/// cells. Ink never creates a value.
List<ReferenceRow> annotateInk(List<ReferenceRow> rows,
    List<FrontReadTarget> targets, List<double?> ink, {List<double?>? glare}) {
  final measured = <String, (double, double?)>{};
  for (var i = 0; i < targets.length && i < ink.length; i++) {
    final value = ink[i];
    if (value != null) {
      measured[targets[i].key] = (value, glare != null && i < glare.length ? glare[i] : null);
    }
  }
  return List.unmodifiable(rows.map((row) => ReferenceRow(row.axle, row.label,
    row.global, List.unmodifiable([
      for (var c = 0; c < row.cells.length; c++)
        if (measured['${row.axle}|${row.label}|$c'] case final m?)
          row.cells[c].withInk(m.$1, glare: m.$2)
        else
          row.cells[c],
    ]))));
}

/// Unit evidence for the whole reference screen: the CORGHI unit setting
/// applies to every angular cell. Established only when at least six cells
/// (and half of the read cells) show an explicit ° and no other unit marker
/// (mm, minutes, inches) appears anywhere in the recognised text. Only the
/// glyph is established; decimal versus sexagesimal notation is not decided
/// and the digits are never converted.
String? establishScreenUnit(List<ReferenceRow> rows, String screenText) {
  final read = rows.expand((r) => r.cells).where((c) => c.candidates.isNotEmpty).toList();
  final explicit = read.where((c) => c.candidates.any((v) => v.endsWith('°'))).length;
  final contrary = RegExp(r"\bmm\b|[0-9]\s*['′\u0022″]|\bpol\b|\binch", caseSensitive: false)
      .hasMatch(screenText);
  if (contrary || explicit < 6 || explicit * 2 < read.length) return null;
  return '°';
}

List<ReferenceRow> applyScreenUnit(List<ReferenceRow> rows, String? unit) =>
    unit == null ? rows : List.unmodifiable(rows.map((row) => ReferenceRow(
      row.axle, row.label, row.global,
      List.unmodifiable(row.cells.map((cell) => cell.withScreenUnit(unit))))));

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
      final raw = entry.value.trim();
      cells[target.column] = ReferenceCell(
        List.unmodifiable({...previous.candidates, candidate}),
        readings: List.unmodifiable([
          ...previous.readings,
          ReferenceReading(candidate, pass: pass, crop: target,
            raw: raw == candidate ? null : raw),
        ]),
        ink: previous.ink, glare: previous.glare, screenUnit: previous.screenUnit,
      );
      changed = true;
    }
    return changed
        ? ReferenceRow(row.axle, row.label, row.global, List.unmodifiable(cells))
        : row;
  }));
}

/// Refine and validate estimated columns with evidence from the axle itself:
/// its own header word (Dado, ES/DIF, Tolerância), or single numeric tokens
/// of at least two recognised rows at a consistent position. A column with
/// neither stays an estimate: it is still used to place candidates, but it
/// is never measured for ink or re-read.
(List<double>, List<bool>) _validateEstimatedColumns(List<double> estimate,
    double gap, double slope, OcrBox? dados, List<OcrBox> sectionWords,
    List<OcrBox> sectionNumbers, List<OcrBox> labels) {
  final centers = [...estimate];
  final supported = List.filled(estimate.length, false);
  final reach = gap * .3;
  final top = labels.map((b) => b.y).reduce(math.min);
  void header(int column, OcrBox? box) {
    if (box != null && !supported[column] && (box.x - estimate[column]).abs() <= reach) {
      centers[column] = box.x;
      supported[column] = true;
    }
  }
  if (dados != null) {
    header(0, dados);
    final split = sectionWords.where((b) => b.y > dados.y && b.y < top &&
        (b.x - dados.x).abs() < gap * .65).toList();
    header(1, _unique(split.where((b) => ['es', 'esq'].contains(_normal(b.text)))));
    header(2, _unique(split.where((b) => ['dir', 'dif'].contains(_normal(b.text)))));
  }
  for (final word in sectionWords.where((b) => b.y < top && _normal(b.text) == 'tolerancia')) {
    header((word.x - estimate[3]).abs() <= (word.x - estimate[4]).abs() ? 3 : 4, word);
  }
  for (var c = 0; c < centers.length; c++) {
    if (supported[c]) continue;
    final xs = <double>[];
    final rows = <OcrBox>{};
    for (final n in sectionNumbers) {
      if (normaliseNumericToken(n.text) == null || n.width > gap * .9) continue;
      final distance = (n.x - centers[c]).abs();
      if (distance > reach) continue;
      final closer = [for (var o = 0; o < centers.length; o++)
        if (o != c && (n.x - centers[o]).abs() <= distance) o];
      if (closer.isNotEmpty) continue;
      for (final label in labels) {
        if ((n.y - (label.y + slope * (n.x - label.x))).abs() <= label.height * .8) {
          rows.add(label);
          xs.add(n.x);
          break;
        }
      }
    }
    if (rows.length >= 2) {
      xs.sort();
      centers[c] = xs[xs.length ~/ 2];
      supported[c] = true;
    }
  }
  return (centers, supported);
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
    var supported = List.filled(5, true);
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
          final (refined, evidence) = _validateEstimatedColumns(
            frontCenters.map((x) => x + shift).toList(), g, frontSlope, dados,
            words.where(inSection).toList(), numberWords.where(inSection).toList(),
            labels.values.toList());
          centers = refined;
          supported = evidence;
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
    final validated = supported.where((v) => v).length;
    diagnostics?[section] = reused
        ? 'Colunas estimadas a partir do eixo dianteiro; $validated/5 confirmadas '
          'por cabeçalhos ou números deste eixo; ${labels.length}/${specs.length} linhas reconhecidas.'
        : 'Colunas detetadas; ${labels.length}/${specs.length} linhas reconhecidas.';
    final columnSupported = supported;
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
            readings.add(ReferenceReading(numeric, pass: word.pass, box: word,
              raw: word.text.trim() == numeric ? null : word.text.trim()));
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
        if (cellTargets != null && columnSupported[c]) {
          // Every applicable cell of a recognised row gets a bounded
          // rectangle for ink measurement; selection for re-reading is
          // separate. Limit it to this row and column, never neighbours.
          // A column estimated from the other axle without its own header
          // or numeric support is not physical evidence: an empty
          // measurement there could be a misplaced rectangle.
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
