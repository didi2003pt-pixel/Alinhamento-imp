import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

enum ScreenKind { empty, reference, unverified }

/// Deliberately conservative: unknown text is never classified as a measured result.
ScreenKind classifyScreen(String raw) {
  final normalised = raw.toLowerCase()
      .replaceAll(RegExp(r'[áàãâä]'), 'a')
      .replaceAll(RegExp(r'[éêèë]'), 'e')
      .replaceAll(RegExp(r'[íìîï]'), 'i')
      .replaceAll(RegExp(r'[óòõôö]'), 'o')
      .replaceAll(RegExp(r'[úùûü]'), 'u')
      .replaceAll('ç', 'c')
      .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
      .trim();
  if (normalised.isEmpty) return ScreenKind.empty;
  if (RegExp(r'resumo (dos |de )?dados (do )?banco').hasMatch(normalised) ||
      (normalised.contains('tolerancia') &&
          normalised.contains('ano inicial') &&
          normalised.contains('ano final') &&
          normalised.contains('diametro de referencia'))) {
    return ScreenKind.reference;
  }
  return ScreenKind.unverified;
}

class OcrResult {
  const OcrResult(this.raw);
  final String raw;
  ScreenKind get kind => classifyScreen(raw);
  // No report eligibility until the verified structured parser exists.
  bool get canIssueReport => false;
}

class OnDeviceOcr {
  Future<OcrResult> read(File image) async {
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final result = await recognizer.processImage(InputImage.fromFilePath(image.path));
      return OcrResult(result.text);
    } finally {
      await recognizer.close();
    }
  }
}

class OcrReviewPage extends StatefulWidget {
  const OcrReviewPage({super.key, required this.photo, this.readText});
  final File photo;
  final Future<OcrResult> Function(File)? readText;
  @override
  State<OcrReviewPage> createState() => _OcrReviewPageState();
}

class _OcrReviewPageState extends State<OcrReviewPage> {
  OcrResult? result;
  bool busy = false;
  String? error;

  Future<void> _read() async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
      result = null;
    });
    try {
      final read = widget.readText ?? OnDeviceOcr().read;
      final output = await read(widget.photo);
      if (mounted) {
        setState(() { result = output; });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          error = 'Não foi possível ler esta fotografia. Confirme se está legível e tente novamente.';
        });
      }
    } finally {
      if (mounted) {
        setState(() { busy = false; });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = result;
    return Scaffold(
      appBar: AppBar(title: const Text('Leitura de fotografia')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text('Reconhecimento local', style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 8),
                const Text('Teste de leitura. Os números, sinais e unidades podem estar incorretos. Não será emitido um relatório.'),
                const SizedBox(height: 18),
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: InteractiveViewer(
                    child: Image.file(widget.photo, height: 240, fit: BoxFit.contain,
                      errorBuilder: (context, error, stack) => const Text('Fotografia indisponível.')),
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: busy ? null : _read,
                  icon: const Icon(Icons.document_scanner_outlined),
                  label: Text(busy ? 'A interpretar…' : 'Ler fotografia'),
                ),
                if (busy) const LinearProgressIndicator(),
                if (error != null) Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                ),
                if (current != null) ...[
                  const SizedBox(height: 18),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.warning_amber_rounded),
                          const SizedBox(height: 8),
                          Text(switch (current.kind) {
                            ScreenKind.reference => 'Valores de referência — não são medições',
                            ScreenKind.empty => 'Não foi detetado texto legível',
                            ScreenKind.unverified => 'Tipo de ecrã não confirmado',
                          }, style: Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 8),
                          const Text('Emissão de relatório bloqueada. A validação de medições será implementada numa etapa posterior.'),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text('Texto reconhecido (por confirmar)', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  SelectableText(current.raw.trim().isEmpty ? 'Sem texto.' : current.raw),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
