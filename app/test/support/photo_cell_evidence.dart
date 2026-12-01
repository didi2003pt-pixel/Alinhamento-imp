import 'dart:io';
import 'package:alignment_center/corghi_reference.dart';
import 'package:alignment_center/ocr_preprocess.dart';
import 'package:alignment_center/ocr_trace.dart';

/// Hybrid replay for validation: ink and reflection are measured again on the
/// photograph with the production code (deterministic, no ML Kit), while
/// targeted re-reads come from the device trace. Cells that the current code
/// selects but that the device never read stay unread: that improvement can
/// only be demonstrated by ML Kit on a device or emulator.
class PhotoCellEvidence implements CellEvidence {
  PhotoCellEvidence(this.trace, this.photo, this.scratch);
  final OcrTrace trace;
  final File photo;
  final Directory scratch;

  @override
  Future<CellMeasurement> measure(List<ReferenceRow> rows, List<FrontReadTarget> targets) async {
    final width = trace.width;
    final sourceWidth = trace.sourceWidth;
    if (width == null || sourceWidth == null) {
      return CellMeasurement(List.filled(targets.length, null));
    }
    final result = prepareCellCrops(CellCropRequest(prepared: photo.path,
      native: photo.path, scale: width / sourceWidth, destination: scratch.path,
      targets: targets, rows: rows, limit: 0));
    return CellMeasurement(result.ink, result.glare);
  }

  @override
  Future<Map<FrontReadTarget, String>> read(List<FrontReadTarget> targets, OcrPass pass) =>
      RecordedCellEvidence(trace).read(targets, pass);
}
