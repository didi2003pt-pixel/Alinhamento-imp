import 'dart:io';
import 'dart:math' as math;
import 'package:image/image.dart' as img;
import 'corghi_reference.dart';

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


class FrontCropRequest {
  const FrontCropRequest(this.source, this.destination, this.targets, {this.alternate = false});
  final bool alternate;
  final String source;
  final String destination;
  final List<FrontReadTarget> targets;
}

/// Crop the prepared image in the same coordinate system as the first OCR.
List<String?> prepareFrontCrops(FrontCropRequest request) {
  final source = img.decodeImage(File(request.source).readAsBytesSync());
  if (source == null) return List.filled(request.targets.length, null);
  final output = <String?>[];
  for (var i = 0; i < request.targets.length; i++) {
    final t = request.targets[i];
    final left = (t.x - t.width / 2).ceil();
    final top = (t.y - t.height / 2).ceil();
    final right = (t.x + t.width / 2).floor();
    final bottom = (t.y + t.height / 2).floor();
    final width = right - left;
    final height = bottom - top;
    if (left < 0 || top < 0 || right > source.width || bottom > source.height ||
        width < 8 || height < 8 || width > 400 || height > 120) {
      output.add(null);
      continue;
    }
    final crop = img.copyCrop(source, x: left, y: top, width: width, height: height);
    final enlarged = img.copyResize(crop, width: width * 3, height: height * 3,
      interpolation: img.Interpolation.linear);
    final prefix = request.alternate ? 'front-original' : 'front';
    final path = '${request.destination}/$prefix-$i.png';
    File(path).writeAsBytesSync(img.encodePng(enlarged));
    output.add(path);
  }
  return output;
}
