import 'dart:convert';
import 'dart:io';
import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';

class RestoreRequest {
  const RestoreRequest(this.zip, this.root, {this.maxBytes = 64 * 1024 * 1024});
  final String zip;
  final String root;
  final int maxBytes;
}

/// Import our own versioned test backup, add new groups, never overwrite
/// existing photos, PDFs or metadata. No extraction of arbitrary ZIP paths.
int restoreTestBackup(RestoreRequest request) {
  final input = File(request.zip);
  if (!input.existsSync() || input.lengthSync() > request.maxBytes + 1024 * 1024) {
    throw const FormatException('ZIP indisponível ou demasiado grande.');
  }
  final archive = ZipDecoder().decodeBytes(input.readAsBytesSync());
  final pathPattern = RegExp(
    r'^(photos/capture-[A-Za-z0-9_-]+/(photo\.[a-z0-9]{2,5}|reference-review-v1\.json)|reference_test_pdfs/reference-[A-Za-z0-9_-]+/(referencias-teste\.pdf|vehicle-v1\.json))$',
  );
  final files = <String, ArchiveFile>{};
  var declared = 0;
  for (final entry in archive) {
    if (!entry.isFile || entry.isSymbolicLink || files.containsKey(entry.name) ||
        (entry.name != 'manifest.json' && !pathPattern.hasMatch(entry.name)) ||
        entry.size < 0 || files.length >= 1000) {
      throw const FormatException('Estrutura ZIP inválida ou não suportada.');
    }
    declared += entry.size;
    if (declared > request.maxBytes + 1024 * 1024 ||
        (entry.name == 'manifest.json' && entry.size > 1024 * 1024)) {
      throw const FormatException('Conteúdo ZIP demasiado grande.');
    }
    files[entry.name] = entry;
  }
  final manifestFile = files.remove('manifest.json');
  if (manifestFile == null) throw const FormatException('Manifesto em falta.');
  final manifest = jsonDecode(utf8.decode(manifestFile.content));
  if (manifest is! Map || manifest['format'] != 'multipneus-test-archive' ||
      manifest['version'] != 2 || manifest['files'] is! List) {
    throw const FormatException('Formato de cópia incompatível.');
  }
  final entries = manifest['files'] as List;
  if (entries.isEmpty || entries.length != files.length) {
    throw const FormatException('Manifesto incompleto.');
  }
  final groups = <String, List<String>>{};
  final seen = <String>{};
  final dates = <String, DateTime>{};
  var total = 0;
  for (final entry in entries) {
    if (entry is! Map || entry['path'] is! String || entry['bytes'] is! int ||
        entry['sha256'] is! String || entry['modified'] is! String) {
      throw const FormatException('Manifesto inválido.');
    }
    final path = entry['path'] as String;
    final file = files[path];
    if (file == null || !seen.add(path) || file.size != entry['bytes']) {
      throw const FormatException('Ficheiro em falta ou tamanho incompatível.');
    }
    total += file.size;
    if (total > request.maxBytes) throw const FormatException('Cópia demasiado grande.');
    final content = file.content;
    if (content.length != file.size || sha256.convert(content).toString() != entry['sha256']) {
      throw const FormatException('Integridade do ficheiro inválida.');
    }
    dates[path] = DateTime.parse(entry['modified'] as String);
    final group = path.substring(0, path.lastIndexOf('/'));
    groups.putIfAbsent(group, () => []).add(path);
  }
  for (final group in groups.entries) {
    final names = group.value.map((p) => p.split('/').last);
    if (group.key.startsWith('photos/')) {
      if (names.where((n) => n.startsWith('photo.')).length != 1) {
        throw const FormatException('Captura sem fotografia única.');
      }
    } else {
      final pdf = group.value.where((p) => p.endsWith('/referencias-teste.pdf')).toList();
      if (pdf.length != 1 || !utf8.decode(files[pdf.single]!.content.take(5).toList(),
          allowMalformed: true).startsWith('%PDF-')) {
        throw const FormatException('Grupo sem PDF de teste válido.');
      }
    }
  }

  final root = Directory(request.root)..createSync(recursive: true);
  final staging = root.createTempSync('restore-');
  final created = <Directory>[];
  try {
    // All content is staged before touching the library.
    for (final group in groups.entries) {
      for (final path in group.value) {
        final file = File('${staging.path}/$path')..createSync(recursive: true);
        file.writeAsBytesSync(files[path]!.content, flush: true);
        file.setLastModifiedSync(dates[path]!);
      }
    }
    for (final group in groups.keys) {
      final kind = group.split('/').first;
      final destination = Directory('${root.path}/$kind')..createSync(recursive: true);
      final prefix = kind == 'photos' ? 'capture-restored-' : 'reference-restored-';
      final folder = destination.createTempSync(prefix);
      created.add(folder);
      // The generated directory is exclusively ours; copy only verified files.
      for (final path in groups[group]!) {
        final name = path.split('/').last;
        final target = File('${folder.path}/$name');
        File('${staging.path}/$path').renameSync(target.path);
        target.setLastModifiedSync(dates[path]!);
      }
    }
    return files.length;
  } catch (_) {
    for (final folder in created.reversed) {
      if (folder.existsSync()) folder.deleteSync(recursive: true);
    }
    rethrow;
  } finally {
    if (staging.existsSync()) staging.deleteSync(recursive: true);
  }
}
