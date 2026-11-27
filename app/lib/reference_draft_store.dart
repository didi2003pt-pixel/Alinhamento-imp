import 'dart:convert';
import 'dart:io';
import 'corghi_reference.dart';

/// Visible notation only: no conversion or report eligibility.
bool validReferenceNotation(String value) =>
    RegExp(r'^[+-][0-9]{1,3}[.,][0-9]{2}°$').hasMatch(value.trim());

/// These reference cells visibly use the degree symbol. On explicit manual
/// confirmation, add only that suffix if absent; never guess a sign or digit.
String? confirmedReferenceNotation(String input) {
  final raw = input.trim().replaceAll('−', '-');
  final value = raw.endsWith('°') ? raw : '$raw°';
  return validReferenceNotation(value) ? value : null;
}

/// One versioned draft per private capture. No OCR candidates are overwritten.
class ReferenceDraftStore {
  ReferenceDraftStore(this.photo);
  final File photo;

  File get _file => File('${photo.parent.path}/reference-review-v1.json');

  static List<int> columns(ReferenceRow row) =>
      row.global ? [0, 3, 4] : [1, 2, 3, 4];

  static String key(ReferenceRow row, int column) =>
      jsonEncode([row.axle, row.label, column]);

  static Set<String> keys(List<ReferenceRow> rows) => {
    for (final row in rows)
      for (final column in columns(row)) key(row, column),
  };

  Future<Map<String, String?>> load(Set<String> allowed) async {
    if (!await _file.exists()) return {};
    final decoded = jsonDecode(await _file.readAsString());
    if (decoded is! Map || decoded['version'] != 1 || decoded['cells'] is! Map) {
      throw const FormatException('Rascunho inválido.');
    }
    final cells = <String, String?>{};
    final raw = decoded['cells'] as Map;
    for (final entry in raw.entries) {
      final k = entry.key;
      final v = entry.value;
      if (k is! String || !allowed.contains(k) ||
          (v != null && (v is! String || !validReferenceNotation(v)))) {
        throw const FormatException('Campos incompatíveis no rascunho.');
      }
      cells[k] = v as String?;
    }
    return cells;
  }

  Future<void> save(Map<String, String?> cells, Set<String> allowed) async {
    if (!await photo.exists()) {
      throw const FileSystemException('Fotografia original indisponível.');
    }
    for (final entry in cells.entries) {
      final value = entry.value;
      if (!allowed.contains(entry.key) ||
          (value != null && !validReferenceNotation(value))) {
        throw const FormatException('Valor ou campo inválido.');
      }
    }
    final temp = File('${_file.path}.tmp');
    try {
      await temp.writeAsString(jsonEncode({'version': 1, 'cells': cells}), flush: true);
      await temp.rename(_file.path);
    } finally {
      if (await temp.exists()) await temp.delete();
    }
  }

  Future<void> remove() async {
    for (final file in [_file, File('${_file.path}.tmp')]) {
      if (await file.exists()) await file.delete();
    }
  }
}
