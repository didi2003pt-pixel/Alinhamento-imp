import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'test_backup.dart';

class TestBackupPage extends StatefulWidget {
  const TestBackupPage({super.key});
  @override
  State<TestBackupPage> createState() => _TestBackupPageState();
}

class _TestBackupPageState extends State<TestBackupPage> {
  bool busy = false;
  String? status;

  Future<void> _export() async {
    if (busy) return;
    final box = context.findRenderObject();
    final origin = box is RenderBox
        ? box.localToGlobal(Offset.zero) & box.size : null;
    setState(() { busy = true; status = null; });
    try {
      final support = await getApplicationSupportDirectory();
      final temp = await getTemporaryDirectory();
      final folder = await temp.createTemp('multipneus-export-');
      final stamp = DateTime.now().toUtc().toIso8601String().replaceAll(':', '-');
      final result = await compute(exportTestBackup, BackupRequest(
        '${support.path}/alignment_center', '${folder.path}/MULTIPNEUS-TESTE-$stamp.zip'));
      if (!mounted) return;
      final shared = await SharePlus.instance.share(ShareParams(
        files: [XFile(result.path, mimeType: 'application/zip')],
        sharePositionOrigin: origin,
      ));
      if (!mounted) return;
      setState(() => status = shared.status == ShareResultStatus.dismissed
        ? 'Partilha cancelada. Os originais foram mantidos.'
        : '${result.count} ficheiros preparados. Confirme se o ZIP ficou guardado no destino escolhido.');
    } catch (error) {
      if (mounted) {
        setState(() => status = error is FormatException ? error.message :
          'Não foi possível exportar. Os originais não foram alterados.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: Scaffold(
      appBar: AppBar(title: const Text('Exportar arquivo de teste')),
      body: SafeArea(child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text('Cria um ZIP com fotografias, correções, PDFs de teste e identificação associada. Não altera os originais.'),
          const SizedBox(height: 12),
          const Text('O ZIP não é encriptado. Guarde apenas num destino privado. Não inclui a futura base de dados de relatórios de clientes. Restauro automático ainda indisponível.'),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: busy ? null : _export,
            icon: const Icon(Icons.archive_outlined),
            label: const Text('Criar e partilhar ZIP'),
          ),
          if (busy) const LinearProgressIndicator(),
          if (status != null) Padding(padding: const EdgeInsets.all(12), child: Text(status!)),
        ],
      )),
    ),
  );
}
