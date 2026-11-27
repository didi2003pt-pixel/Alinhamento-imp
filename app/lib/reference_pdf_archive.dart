import 'dart:io';
import 'dart:convert';
import 'dart:typed_data';
import 'package:path_provider/path_provider.dart';
import 'vehicle_identity.dart';

/// Separate archive for experimental reference PDFs, never customer reports.
class ReferencePdfArchive {
  ReferencePdfArchive({Future<Directory> Function()? directory})
      : _directory = directory ?? _defaultDirectory;
  final Future<Directory> Function() _directory;

  static Future<Directory> _defaultDirectory() async {
    final app = await getApplicationSupportDirectory();
    return Directory('${app.path}/alignment_center/reference_test_pdfs');
  }

  Future<File> save(Uint8List bytes, {VehicleIdentity identity = const VehicleIdentity()}) async {
    if (bytes.length < 5 || String.fromCharCodes(bytes.take(5)) != '%PDF-') {
      throw const FormatException('PDF inválido.');
    }
    final root = await _directory();
    await root.create(recursive: true);
    final folder = await root.createTemp('reference-');
    try {
      final temp = File('${folder.path}/pending.tmp');
      await temp.writeAsBytes(bytes, flush: true);
      if (!identity.isEmpty) {
        await File('${folder.path}/vehicle-v1.json').writeAsString(
          jsonEncode(identity.toJson()), flush: true);
      }
      return await temp.rename('${folder.path}/referencias-teste.pdf');
    } catch (_) {
      await folder.delete(recursive: true);
      rethrow;
    }
  }

  Future<VehicleIdentity> identityFor(File pdf) async {
    final metadata = File('${pdf.parent.path}/vehicle-v1.json');
    if (!await metadata.exists()) return const VehicleIdentity();
    return VehicleIdentity.fromJson(jsonDecode(await metadata.readAsString()));
  }

  Future<List<File>> list() async {
    final root = await _directory();
    if (!await root.exists()) return [];
    final files = <File>[];
    await for (final entity in root.list(recursive: true, followLinks: false)) {
      if (entity is File && entity.uri.pathSegments.last == 'referencias-teste.pdf') {
        files.add(entity);
      }
    }
    files.sort((a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()));
    return files;
  }
}
