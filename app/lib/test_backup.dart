import 'dart:convert';
import 'dart:io';
import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';

class BackupRequest {
  const BackupRequest(this.root, this.destination,
    {this.maxBytes = 64 * 1024 * 1024});
  final String root;
  final String destination;
  final int maxBytes;
}

class BackupExport {
  const BackupExport(this.path, this.count, this.sourceBytes);
  final String path;
  final int count;
  final int sourceBytes;
}

/// Export the experimental file archive only, not the future customer database.
/// Run in a worker isolate; never modify original data.
BackupExport exportTestBackup(BackupRequest request) {
  final root = Directory(request.root);
  final output = File(request.destination);
  if (!root.existsSync()) throw const FormatException('Arquivo local indisponível.');
  if (output.existsSync()) throw const FormatException('Destino já existe.');
  final archive = Archive();
  final manifest = <Map<String, Object>>[];
  var total = 0;
  final pathPattern = RegExp(
    r'^(photos/capture-[A-Za-z0-9_-]+/(photo\.[a-z0-9]{2,5}|reference-review-v1\.json)|reference_test_pdfs/reference-[A-Za-z0-9_-]+/(referencias-teste\.pdf|vehicle-v1\.json))$',
  );
  for (final entity in root.listSync(recursive: true, followLinks: false)) {
    if (entity is! File) continue;
    final relative = entity.path.substring(root.path.length + 1)
        .replaceAll(Platform.pathSeparator, '/');
    if (!pathPattern.hasMatch(relative)) continue;
    final stat = entity.statSync();
    if (stat.size > request.maxBytes - total) {
      throw const FormatException('Arquivo demasiado grande para esta versão de exportação.');
    }
    final data = entity.readAsBytesSync();
    final after = entity.statSync();
    if (data.length != stat.size || after.size != stat.size ||
        after.modified != stat.modified) {
      throw const FormatException('O arquivo mudou durante a exportação. Tente novamente.');
    }
    total += data.length;
    archive.addFile(ArchiveFile(relative, data.length, data));
    manifest.add({'path': relative, 'bytes': data.length,
      'modified': stat.modified.toUtc().toIso8601String(),
      'sha256': sha256.convert(data).toString()});
  }
  if (manifest.isEmpty) throw const FormatException('Ainda não existem ficheiros de teste para exportar.');
  final metadata = utf8.encode(jsonEncode({
    'format': 'multipneus-test-archive', 'version': 2,
    'createdAt': DateTime.now().toUtc().toIso8601String(),
    'files': manifest,
  }));
  archive.addFile(ArchiveFile('manifest.json', metadata.length, metadata));
  final bytes = ZipEncoder().encode(archive);
  final pending = File('${output.path}.tmp');
  try {
    pending.writeAsBytesSync(bytes, flush: true);
    pending.renameSync(output.path);
    return BackupExport(output.path, manifest.length, total);
  } finally {
    if (pending.existsSync()) pending.deleteSync();
  }
}
