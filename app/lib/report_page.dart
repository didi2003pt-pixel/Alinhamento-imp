import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'corghi_reference.dart';
import 'reference_pdf.dart';
import 'reference_pdf_archive.dart';
import 'reference_test_pdf_preview.dart';
import 'screen_photo.dart';
import 'vehicle_identity.dart';
import 'workshop_profile.dart';

enum ReportKind { reference, photoOnly }

/// Builds the document once, archives it automatically and offers the two
/// operator actions: print and share.
class ReportPage extends StatefulWidget {
  const ReportPage({super.key, required this.kind, required this.rows, required this.reviewed,
      required this.photo, required this.workshop, this.identity = const VehicleIdentity(),
      this.screenCrop, this.attachPhoto = false, this.archive, this.now});
  final ReportKind kind;
  final List<ReferenceRow> rows;
  final Map<String, String?> reviewed;
  final VehicleIdentity identity;
  final File photo;
  final ScreenCrop? screenCrop;
  final bool attachPhoto;
  final WorkshopProfile workshop;
  final ReferencePdfArchive? archive;
  final DateTime Function()? now;

  @override
  State<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends State<ReportPage> {
  late final DateTime date = (widget.now ?? DateTime.now)();
  late final Future<Uint8List> _pdf = _generate();
  String? note;

  Future<Uint8List> _generate() async {
    final workshop = await widget.workshop.load();
    Uint8List? photo;
    if (widget.attachPhoto || widget.kind == ReportKind.photoOnly) {
      try {
        photo = await compute(prepareScreenPhoto,
          ScreenPhotoRequest(widget.photo.path, crop: widget.screenCrop));
      } catch (_) {
        if (widget.kind == ReportKind.photoOnly) rethrow;
        if (mounted) setState(() => note = 'Não foi possível anexar a fotografia; o relatório foi gerado sem ela.');
      }
    }
    final bytes = widget.kind == ReportKind.photoOnly
        ? await ReferencePdf.photoOnly(screenPhoto: photo!, date: date,
            identity: widget.identity, workshop: workshop, cropped: widget.screenCrop != null)
        : await ReferencePdf.preview(rows: widget.rows, reviewed: widget.reviewed, date: date,
            identity: widget.identity, workshop: workshop, screenPhoto: photo);
    try {
      await (widget.archive ?? ReferencePdfArchive()).save(bytes, identity: widget.identity);
    } catch (_) {
      if (mounted) setState(() => note = 'Não foi possível guardar no arquivo; pode imprimir ou partilhar.');
    }
    return bytes;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Relatório')),
    body: Column(children: [
      if (note != null)
        Padding(padding: const EdgeInsets.all(8), child: Text(note!)),
      Expanded(child: PdfReportView(bytes: _pdf,
        fileName: reportFileName(date, plate: widget.identity.plate))),
    ]),
  );
}
