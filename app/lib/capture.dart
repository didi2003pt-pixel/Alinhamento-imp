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

class CapturePage extends StatefulWidget {
  const CapturePage({super.key, required this.service, required this.onStorageChanged, required this.onBack});
  final CaptureService service;
  final VoidCallback onStorageChanged;
  final VoidCallback onBack;
  @override
  State<CapturePage> createState() => _CapturePageState();
}

class _CapturePageState extends State<CapturePage> {
  XFile? preview;
  List<File> saved = [];
  bool busy = true;
  String? message;
  bool failed = false;

  @override
  void initState() {
    super.initState();
    _initialise();
  }

  Future<void> _initialise() async {
    try {
      final images = await widget.service.listSaved();
      final recovered = await widget.service.recover();
      if (!mounted) return;
      setState(() {
        saved = images;
        preview = recovered;
        message = recovered == null ? null : 'Fotografia recuperada. Confirme antes de guardar.';
      });
    } catch (_) {
      if (mounted) setState(() { failed = true; message = 'Não foi possível carregar as capturas.'; });
    } finally {
      if (mounted) setState(() { busy = false; });
    }
  }

  Future<void> _pick(ImageSource source) async {
    setState(() { busy = true; message = null; failed = false; });
    try {
      final image = await widget.service.pick(source);
      if (mounted && image != null) setState(() { preview = image; });
    } catch (_) {
      if (mounted) setState(() { failed = true; message = 'Não foi possível abrir a imagem. Verifique as permissões e tente novamente.'; });
    } finally {
      if (mounted) setState(() { busy = false; });
    }
  }

  Future<void> _save() async {
    final image = preview;
    if (image == null) return;
    setState(() { busy = true; message = null; failed = false; });
    try {
      final file = await widget.service.save(image);
      widget.onStorageChanged();
      if (!mounted) return;
      setState(() {
        saved = [file, ...saved];
        preview = null;
        message = 'Fotografia guardada no dispositivo. Ainda não é um relatório.';
      });
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (context) => OcrReviewPage(photo: file),
      ));
    } catch (error) {
      if (mounted) {
        setState(() {
          failed = true;
          message = error is FormatException ? error.message : 'Não foi possível guardar a fotografia.';
        });
      }
    } finally {
      if (mounted) setState(() { busy = false; });
    }
  }

  Future<void> _delete(File file) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar fotografia?'),
        content: const Text('Esta captura e as respetivas correções serão removidas do dispositivo.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Eliminar')),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    setState(() { busy = true; message = null; failed = false; });
    try {
      await widget.service.remove(file);
      widget.onStorageChanged();
      if (mounted) setState(() { saved.remove(file); message = 'Fotografia eliminada.'; });
    } catch (_) {
      if (mounted) setState(() { failed = true; message = 'Não foi possível eliminar a fotografia.'; });
    } finally {
      if (mounted) setState(() { busy = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final selected = preview;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Novo relatório', style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 8),
        const Text('Fotografe o ecrã completo das medições finais. Evite reflexos e confirme que todos os valores estão legíveis.'),
        const SizedBox(height: 18),
        FilledButton.icon(
          onPressed: busy ? null : () => _pick(ImageSource.camera),
          icon: const Icon(Icons.camera_alt_outlined),
          label: const Text('Fotografar alinhamento'),
        ),
        OutlinedButton.icon(
          onPressed: busy ? null : () => _pick(ImageSource.gallery),
          icon: const Icon(Icons.photo_library_outlined),
          label: const Text('Importar da galeria'),
        ),
        if (busy) const LinearProgressIndicator(),
        if (message != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(message!, style: TextStyle(color: failed ? Theme.of(context).colorScheme.error : const Color(0xFF176B36))),
          ),
        if (selected != null) ...[
          const SizedBox(height: 18),
          Text('Confirmar fotografia', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Image.file(File(selected.path), height: 240, fit: BoxFit.contain,
              errorBuilder: (context, error, stack) => const Text('Não foi possível apresentar esta imagem. Tente outra fotografia.')),
          ),
          const SizedBox(height: 8),
          const Text('Confirme os sinais, os números e a legibilidade. Guarde a fotografia para testar a leitura.'),
          FilledButton(onPressed: busy ? null : _save, child: const Text('Guardar e interpretar')),
          TextButton(onPressed: busy ? null : () => setState(() { preview = null; }), child: const Text('Descartar fotografia')),
        ],
        const SizedBox(height: 20),
        Text('Capturas guardadas', style: Theme.of(context).textTheme.titleLarge),
        if (saved.isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Text('Ainda não existem fotografias guardadas.')),
        for (final file in saved)
          Card(
            child: ListTile(
              leading: Image.file(file, width: 52, height: 52, fit: BoxFit.cover,
                errorBuilder: (context, error, stack) => const Icon(Icons.broken_image_outlined)),
              title: const Text('Fotografia de alinhamento'),
              subtitle: const Text('Abrir leitura'),
              onTap: busy ? null : () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (context) => OcrReviewPage(photo: file),
                ),
              ),
              trailing: IconButton(
                tooltip: 'Eliminar fotografia',
                onPressed: busy ? null : () => _delete(file),
                icon: const Icon(Icons.delete_outline),
              ),
            ),
          ),
        const SizedBox(height: 12),
        OutlinedButton(onPressed: busy ? null : widget.onBack, child: const Text('Voltar ao início')),
        const SizedBox(height: 12),
        const Text('Versão experimental: toque numa fotografia guardada para testar a leitura local. Não emite PDFs. Não utilizar dados reais de clientes.'),
      ],
    );
  }
}
