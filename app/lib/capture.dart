import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'ocr.dart';
import 'reference_draft_store.dart';

abstract class CaptureService {
  Future<XFile?> pick(ImageSource source);
  Future<XFile?> recover();
  Future<List<File>> listSaved();
  Future<File> save(XFile image);
  Future<void> remove(File image);
}

class LocalCaptureService implements CaptureService {
  LocalCaptureService({Future<Directory> Function()? directory})
      : _directory = directory ?? _defaultDirectory;
  final Future<Directory> Function() _directory;
  final ImagePicker _picker = ImagePicker();

  static Future<Directory> _defaultDirectory() async {
    final app = await getApplicationSupportDirectory();
    return Directory('${app.path}/alignment_center/photos');
  }

  @override
  Future<XFile?> pick(ImageSource source) =>
      _picker.pickImage(source: source, requestFullMetadata: false);

  @override
  Future<XFile?> recover() async {
    if (!Platform.isAndroid) return null;
    final result = await _picker.retrieveLostData();
    if (result.isEmpty) return null;
    if (result.exception != null) throw result.exception!;
    return result.files?.firstOrNull;
  }

  @override
  Future<List<File>> listSaved() async {
    final root = await _directory();
    await root.create(recursive: true);
    final files = <File>[];
    await for (final entity in root.list(recursive: true, followLinks: false)) {
      if (entity is File && entity.uri.pathSegments.last.startsWith('photo.')) {
        files.add(entity);
      }
    }
    files.sort((a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()));
    return files;
  }

  @override
  Future<File> save(XFile image) async {
    final length = await image.length();
    if (length == 0 || length > 30 * 1024 * 1024) {
      throw const FormatException('Fotografia vazia ou superior a 30 MB.');
    }
    final buffer = await ui.ImmutableBuffer.fromFilePath(image.path);
    try {
      final descriptor = await ui.ImageDescriptor.encoded(buffer);
      try {
        final short = descriptor.width < descriptor.height ? descriptor.width : descriptor.height;
        final long = descriptor.width > descriptor.height ? descriptor.width : descriptor.height;
        if (short < 480 || long < 640) {
          throw const FormatException('Resolução insuficiente. Fotografe novamente.');
        }
      } finally {
        descriptor.dispose();
      }
    } finally {
      buffer.dispose();
    }
    final root = await _directory();
    await root.create(recursive: true);
    final folder = await root.createTemp('capture-');
    final extension = image.name.split('.').last.toLowerCase();
    final safe = RegExp(r'^[a-z0-9]{2,5}$').hasMatch(extension) ? extension : 'img';
    final target = File('${folder.path}/photo.$safe');
    try {
      await image.saveTo(target.path);
      return target;
    } catch (_) {
      await folder.delete(recursive: true);
      rethrow;
    }
  }

  @override
  Future<void> remove(File image) async {
    final root = await _directory();
    final parent = image.parent;
    if (parent.parent.absolute.path != root.absolute.path ||
        !parent.uri.pathSegments.where((s) => s.isNotEmpty).last.startsWith('capture-') ||
        !image.uri.pathSegments.last.startsWith('photo.')) {
      throw const FileSystemException('Caminho de captura inválido.');
    }
    await ReferenceDraftStore(image).remove();
    await image.delete();
    if (await parent.list().isEmpty) await parent.delete();
  }
}

/// Pick a photograph (camera or gallery), store it privately and open the
/// reading. Returns a message for the operator when something failed.
Future<String?> captureAndOpen(BuildContext context, CaptureService service,
    ImageSource source, {VoidCallback? onStored}) async {
  try {
    final image = await service.pick(source);
    if (image == null) return null;
    final file = await service.save(image);
    onStored?.call();
    if (!context.mounted) return null;
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => OcrReviewPage(photo: file)));
    return null;
  } on FormatException catch (error) {
    return error.message;
  } catch (_) {
    return 'Não foi possível abrir a imagem. Verifique as permissões e tente novamente.';
  }
}

/// Earlier photographs, to read again or delete. Secondary to the main flow.
class SavedCapturesPage extends StatefulWidget {
  const SavedCapturesPage({super.key, required this.service, required this.onStorageChanged});
  final CaptureService service;
  final VoidCallback onStorageChanged;
  @override
  State<SavedCapturesPage> createState() => _SavedCapturesPageState();
}

class _SavedCapturesPageState extends State<SavedCapturesPage> {
  List<File> saved = [];
  bool busy = true;
  String? message;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final images = await widget.service.listSaved();
      if (mounted) setState(() => saved = images);
    } catch (_) {
      if (mounted) setState(() => message = 'Não foi possível carregar as fotografias.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _delete(File file) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar fotografia?'),
        content: const Text('Esta fotografia e as respetivas correções serão removidas do dispositivo. '
          'Os relatórios já gerados não são afetados.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Eliminar')),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    setState(() { busy = true; message = null; });
    try {
      await widget.service.remove(file);
      widget.onStorageChanged();
      if (mounted) setState(() { saved.remove(file); message = 'Fotografia eliminada.'; });
    } catch (_) {
      if (mounted) setState(() => message = 'Não foi possível eliminar a fotografia.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  String _date(File file) {
    final d = file.lastModifiedSync();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(d.day)}/${two(d.month)}/${d.year} ${two(d.hour)}:${two(d.minute)}';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Fotografias guardadas')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (busy) const LinearProgressIndicator(),
        if (message != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(message!)),
        if (!busy && saved.isEmpty) const Text('Ainda não existem fotografias guardadas.'),
        for (final file in saved)
          Card(child: ListTile(
            leading: Image.file(file, width: 52, height: 52, fit: BoxFit.cover,
              errorBuilder: (context, error, stack) => const Icon(Icons.broken_image_outlined)),
            title: Text(_date(file)),
            subtitle: const Text('Ler novamente'),
            onTap: busy ? null : () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => OcrReviewPage(photo: file))),
            trailing: IconButton(
              tooltip: 'Eliminar fotografia',
              onPressed: busy ? null : () => _delete(file),
              icon: const Icon(Icons.delete_outline),
            ),
          )),
      ],
    ),
  );
}
