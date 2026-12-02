import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';

/// Optional workshop contact lines printed in the document header, as typed
/// by the owner (address, telephone, e-mail). Nothing is ever pre-filled.
class WorkshopProfile {
  WorkshopProfile({Future<Directory> Function()? directory})
      : _directory = directory ?? _default;
  final Future<Directory> Function() _directory;

  static const maxLines = 4;
  static const maxLength = 60;

  static Future<Directory> _default() async =>
      Directory('${(await getApplicationSupportDirectory()).path}/alignment_center');

  Future<File> get _file async => File('${(await _directory()).path}/workshop-v1.json');

  /// Trimmed, non-empty lines within the printed limits.
  static List<String> clean(String text) => [
    for (final line in const LineSplitter().convert(text))
      if (line.trim().isNotEmpty) line.trim(),
  ].take(maxLines).map((l) => l.length > maxLength ? l.substring(0, maxLength) : l).toList();

  Future<List<String>> load() async {
    try {
      final file = await _file;
      if (!await file.exists()) return const [];
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map || decoded['version'] != 1 || decoded['lines'] is! List) return const [];
      return clean((decoded['lines'] as List).whereType<String>().join('\n'));
    } catch (_) {
      return const [];
    }
  }

  Future<void> save(String text) async {
    final file = await _file;
    await file.parent.create(recursive: true);
    final temp = File('${file.path}.tmp');
    await temp.writeAsString(jsonEncode({'version': 1, 'lines': clean(text)}), flush: true);
    await temp.rename(file.path);
  }
}
