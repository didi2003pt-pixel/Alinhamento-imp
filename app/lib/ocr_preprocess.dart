import 'dart:io';
import 'dart:math' as math;
import 'package:image/image.dart' as img;

/// Runs in a worker isolate; does not modify the source. Both OCR images
/// share the same pixel coordinates. The second pass isolates blue text.
List<String> prepareOcrImages(List<String> paths) {
  final decoded = img.decodeImage(File(paths[0]).readAsBytesSync());
  if (decoded == null) throw const FormatException('Imagem não suportada.');
  var original = img.bakeOrientation(decoded);
  final longest = math.max(original.width, original.height);
  final target = math.min(2400, (longest * 1.45).round());
  if (target != longest) {
    original = original.width >= original.height
        ? img.copyResize(original, width: target, interpolation: img.Interpolation.linear)
        : img.copyResize(original, height: target, interpolation: img.Interpolation.linear);
  }
  final blue = img.Image(width: original.width, height: original.height, numChannels: 3);
  for (final p in original) {
    final dominance = p.b.toDouble() - math.max(p.r.toDouble(), p.g.toDouble());
    final grey = (255 - (dominance - 8) * 5).clamp(0, 255).round();
    blue.setPixelRgb(p.x, p.y, grey, grey, grey);
  }
  File(paths[1]).writeAsBytesSync(img.encodePng(original));
  File(paths[2]).writeAsBytesSync(img.encodePng(blue));
  return [paths[1], paths[2]];
}
