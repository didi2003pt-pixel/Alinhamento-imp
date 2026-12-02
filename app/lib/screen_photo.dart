import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:image/image.dart' as img;
import 'corghi_reference.dart';
import 'ocr_trace.dart';

/// Region of the photographed table and its tilt, in the photograph's own
/// (oriented, full resolution) pixel coordinates.
class ScreenCrop {
  const ScreenCrop(this.left, this.top, this.right, this.bottom, this.slope);
  final double left;
  final double top;
  final double right;
  final double bottom;

  /// Row tilt (dy/dx) measured from numbers read on the same row.
  final double slope;
}

/// Table region from recognised labels and numbers of the reference screen.
/// Null when too little was recognised to locate the table reliably; the
/// whole photograph is then used.
ScreenCrop? screenCropFor(OcrPage page, double scale) => _cropFor([
  for (final line in page.lines)
    if (isReferenceTableLabel(line.line.text)) line.line.box(),
  for (final line in page.lines)
    for (final e in line.elements)
      if (normaliseNumericToken(e.text) != null) e.box(),
], scale);

ScreenCrop? _cropFor(List<OcrBox> anchors, double scale) {
  if (scale <= 0 || anchors.length < 6) return null;
  final heights = anchors.map((b) => b.height).toList()..sort();
  final h = heights[heights.length ~/ 2];
  final numbers = anchors.where((b) => normaliseNumericToken(b.text) != null).toList();
  final slopes = <double>[];
  for (var i = 0; i < numbers.length; i++) {
    for (var j = i + 1; j < numbers.length; j++) {
      final a = numbers[i];
      final b = numbers[j];
      final dx = b.x - a.x;
      final dy = b.y - a.y;
      if (dx.abs() > h * 3 && dy.abs() < h * .5) slopes.add(dy / dx);
    }
  }
  slopes.sort();
  final slope = slopes.isEmpty ? 0.0 : slopes[slopes.length ~/ 2].clamp(-.14, .14).toDouble();
  var left = anchors.map((b) => b.x - b.width / 2).reduce(math.min);
  var right = anchors.map((b) => b.x + b.width / 2).reduce(math.max);
  var top = anchors.map((b) => b.y - b.height / 2).reduce(math.min);
  var bottom = anchors.map((b) => b.y + b.height / 2).reduce(math.max);
  final padX = (right - left) * .04;
  left -= padX;
  right += padX;
  top -= h * 1.5;
  bottom += h * 1.5;
  return ScreenCrop(left / scale, top / scale, right / scale, bottom / scale, slope);
}

class ScreenPhotoRequest {
  const ScreenPhotoRequest(this.photo, {this.crop, this.maxWidth = 1800});
  final String photo;
  final ScreenCrop? crop;
  final int maxWidth;
}

/// Worker isolate: the photograph straightened by the measured tilt and
/// cropped to the table, as JPEG. Pixels are only rotated, cropped and
/// scaled; no digit is redrawn or enhanced, so the printed numbers are
/// exactly those of the photograph.
Uint8List prepareScreenPhoto(ScreenPhotoRequest request) {
  final decoded = img.decodeImage(File(request.photo).readAsBytesSync());
  if (decoded == null) throw const FormatException('Imagem não suportada.');
  var image = img.bakeOrientation(decoded);
  final crop = request.crop;
  if (crop != null) {
    final left = crop.left.clamp(0, image.width - 1).floor();
    final top = crop.top.clamp(0, image.height - 1).floor();
    final right = crop.right.clamp(left + 1, image.width).ceil();
    final bottom = crop.bottom.clamp(top + 1, image.height).ceil();
    image = img.copyCrop(image, x: left, y: top, width: right - left, height: bottom - top);
    final degrees = math.atan(crop.slope) * 180 / math.pi;
    if (degrees.abs() >= .2) {
      final width = image.width;
      final height = image.height;
      final rotated = img.copyRotate(image, angle: -degrees,
        interpolation: img.Interpolation.linear);
      // Trim the corners the rotation added, keeping the original extent.
      image = img.copyCrop(rotated,
        x: ((rotated.width - width) / 2).round(), y: ((rotated.height - height) / 2).round(),
        width: width, height: height);
    }
  }
  if (image.width > request.maxWidth) {
    image = img.copyResize(image, width: request.maxWidth, interpolation: img.Interpolation.average);
  }
  return Uint8List.fromList(img.encodeJpg(image, quality: 88));
}
