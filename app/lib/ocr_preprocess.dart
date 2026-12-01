import 'dart:io';
import 'dart:math' as math;
import 'package:image/image.dart' as img;
import 'corghi_reference.dart';

/// Both prepared OCR images share the same pixel coordinates. The source
/// size is after EXIF orientation, so prepared = source * [scale].
class PreparedOcrImages {
  const PreparedOcrImages(this.original, this.blue, this.width, this.height,
      this.sourceWidth, this.sourceHeight, {this.nativeRaw, this.timings = const {}});
  final String original;
  final String blue;
  final int width;
  final int height;
  final int sourceWidth;
  final int sourceHeight;

  /// Oriented original pixels as raw RGB bytes, so the cell stage does not
  /// decode the JPEG a second time. Null when it could not be written.
  final String? nativeRaw;

  /// Sub-stage durations in milliseconds, for the diagnostic trace.
  final Map<String, int> timings;
  double get scale => width / sourceWidth;
}

/// Blue text dominance: positive where blue exceeds red and green.
/// The CORGHI screen draws values in blue on a grey/green background.
double blueDominance(img.Pixel p) =>
    p.b.toDouble() - math.max(p.r.toDouble(), p.g.toDouble());

/// Whole-image blue pass: fixed gain, unchanged since Alpha 2 so the table
/// anchors keep their validated behaviour.
int fixedGainGrey(double dominance) => (255 - (dominance - 8) * 5).clamp(0, 255).round();

/// Runs in a worker isolate; does not modify the source. Paths: photo,
/// prepared colour output, prepared blue output and, optionally, raw native
/// RGB output. The blue pass isolates blue text for the whole-image read.
PreparedOcrImages prepareOcrImages(List<String> paths) {
  final timings = <String, int>{};
  final watch = Stopwatch()..start();
  void lap(String name) {
    timings[name] = watch.elapsedMilliseconds;
    watch.reset();
  }
  final decoded = img.decodeImage(File(paths[0]).readAsBytesSync());
  if (decoded == null) throw const FormatException('Imagem não suportada.');
  var source = img.bakeOrientation(decoded);
  if (source.numChannels != 3 || source.format != img.Format.uint8) {
    source = source.convert(format: img.Format.uint8, numChannels: 3);
  }
  lap('decode');
  String? nativeRaw;
  if (paths.length > 3) {
    try {
      File(paths[3]).writeAsBytesSync(source.getBytes(order: img.ChannelOrder.rgb));
      nativeRaw = paths[3];
    } catch (_) {
      nativeRaw = null; // The cell stage decodes the photograph instead.
    }
    lap('raw');
  }
  var original = source;
  final longest = math.max(original.width, original.height);
  final target = math.min(2400, (longest * 1.45).round());
  if (target != longest) {
    original = original.width >= original.height
        ? img.copyResize(original, width: target, interpolation: img.Interpolation.linear)
        : img.copyResize(original, height: target, interpolation: img.Interpolation.linear);
  }
  lap('resize');
  final blue = img.Image(width: original.width, height: original.height, numChannels: 3);
  for (final p in original) {
    final grey = fixedGainGrey(blueDominance(p));
    blue.setPixelRgb(p.x, p.y, grey, grey, grey);
  }
  lap('blue');
  // Temporary OCR inputs: PNG is lossless at any level; level 1 is faster.
  File(paths[1]).writeAsBytesSync(img.encodePng(original, level: 1));
  File(paths[2]).writeAsBytesSync(img.encodePng(blue, level: 1));
  lap('encode');
  return PreparedOcrImages(paths[1], paths[2], original.width, original.height,
    source.width, source.height, nativeRaw: nativeRaw, timings: Map.unmodifiable(timings));
}

/// Fraction of near-white pixels (reflection washing out the screen).
double glareFraction(img.Image crop) {
  var white = 0;
  var total = 0;
  for (final p in crop) {
    total++;
    if ((p.r + p.g + p.b) / 3 > 235) white++;
  }
  return total == 0 ? 0 : white / total;
}

/// Blue dominance above which a pixel counts as screen text for ink.
const inkDominance = 35.0;

/// Fraction of pixels carrying blue screen text.
double inkFraction(img.Image crop) {
  var ink = 0;
  var total = 0;
  for (final p in crop) {
    total++;
    if (blueDominance(p) > inkDominance) ink++;
  }
  return total == 0 ? 0 : ink / total;
}

/// Half-maximum contrast for blue screen text. The background (median
/// dominance) maps to white and the text level (97th percentile) to black,
/// with the transition centred between them. A fixed high gain thickens
/// strokes until the small "+" fuses with the first digit and the degree
/// ring closes; a half-maximum threshold preserves stroke widths and adapts
/// to glare, which lowers the text level locally.
img.Image adaptiveBlueContrast(img.Image crop) {
  final values = <double>[for (final p in crop) blueDominance(p)]..sort();
  final out = img.Image(width: crop.width, height: crop.height, numChannels: 3);
  if (values.isEmpty) return out;
  final background = values[values.length ~/ 2];
  final text = values[math.min(values.length - 1, (values.length * .97).floor())];
  final range = text - background;
  for (final p in crop) {
    int grey;
    if (range < 20) {
      grey = 255; // No measurable blue text: do not amplify noise.
    } else {
      final mid = background + range / 2;
      final half = range / 4;
      grey = ((mid + half - blueDominance(p)) / (2 * half) * 255).clamp(0, 255).round();
    }
    out.setPixelRgb(p.x, p.y, grey, grey, grey);
  }
  return out;
}

class CellCropRequest {
  const CellCropRequest({
    required this.prepared,
    required this.destination,
    required this.targets,
    required this.rows,
    this.native,
    this.nativeRaw,
    this.sourceWidth = 0,
    this.sourceHeight = 0,
    this.scale = 1,
    this.limit = 20,
  });

  /// Raw RGB pixels of the oriented original, written by [prepareOcrImages].
  final String? nativeRaw;
  final int sourceWidth;
  final int sourceHeight;

  /// Prepared colour image; used when the original cannot be decoded.
  final String prepared;

  /// Original photograph, cropped at native resolution when available.
  final String? native;

  /// Prepared pixels per native pixel.
  final double scale;
  final String destination;
  final List<FrontReadTarget> targets;
  final List<ReferenceRow> rows;
  final int limit;
}

class CellCropResult {
  const CellCropResult(this.ink, this.blue, this.colour,
      {required this.native, this.glare = const [], this.timings = const {}});

  /// Ink fraction per request target, null when outside the image.
  final List<double?> ink;

  /// Near-white fraction per request target, null when outside the image.
  final List<double?> glare;
  final Map<String, int> timings;

  /// Target index to crop file. Only cells selected for re-reading.
  final Map<int, String> blue;
  final Map<int, String> colour;

  /// True when crops came from the original photograph's pixels.
  final bool native;
}

/// Runs in a worker isolate. Decodes the photograph once, measures ink in
/// every cell rectangle, selects cells to re-read and writes two variants
/// of each: adaptive blue contrast and original colour. Upscaling a
/// downsampled image cannot restore detail lost in the reduction, so crops
/// are taken from the original pixels when the photograph decodes.
CellCropResult prepareCellCrops(CellCropRequest request) {
  final timings = <String, int>{};
  final watch = Stopwatch()..start();
  img.Image? source;
  var factor = 1.0;
  var native = false;
  final nativePath = request.native;
  final rawPath = request.nativeRaw;
  if (rawPath != null && request.scale > 0 && request.scale <= 1 &&
      request.sourceWidth > 0 && request.sourceHeight > 0) {
    try {
      final bytes = File(rawPath).readAsBytesSync();
      if (bytes.length == request.sourceWidth * request.sourceHeight * 3) {
        source = img.Image.fromBytes(width: request.sourceWidth,
          height: request.sourceHeight, bytes: bytes.buffer,
          bytesOffset: bytes.offsetInBytes, numChannels: 3, order: img.ChannelOrder.rgb);
        factor = 1 / request.scale;
        native = true;
      }
    } catch (_) {
      source = null;
    }
  }
  if (source == null && nativePath != null && request.scale > 0 && request.scale <= 1) {
    try {
      final decoded = img.decodeImage(File(nativePath).readAsBytesSync());
      if (decoded != null) {
        source = img.bakeOrientation(decoded);
        factor = 1 / request.scale;
        native = true;
      }
    } catch (_) {
      source = null;
    }
  }
  if (source == null) {
    source = img.decodeImage(File(request.prepared).readAsBytesSync());
    factor = 1;
    native = false;
  }
  if (source == null) {
    return CellCropResult(List.filled(request.targets.length, null), const {}, const {},
      native: false);
  }
  timings['source'] = watch.elapsedMilliseconds;
  watch.reset();
  final preparedWidth = source.width / factor;
  final preparedHeight = source.height / factor;
  final crops = <int, img.Image>{};
  final sizes = <int, (int, int)>{};
  final ink = <double?>[];
  final glare = <double?>[];
  for (var i = 0; i < request.targets.length; i++) {
    final t = request.targets[i];
    final left = (t.x - t.width / 2).ceil();
    final top = (t.y - t.height / 2).ceil();
    final right = (t.x + t.width / 2).floor();
    final bottom = (t.y + t.height / 2).floor();
    final width = right - left;
    final height = bottom - top;
    if (left < 0 || top < 0 || right > preparedWidth || bottom > preparedHeight ||
        width < 8 || height < 8 || width > 400 || height > 120) {
      ink.add(null);
      glare.add(null);
      continue;
    }
    final crop = img.copyCrop(source,
      x: (left * factor).round(), y: (top * factor).round(),
      width: math.max(1, (width * factor).round()),
      height: math.max(1, (height * factor).round()));
    crops[i] = crop;
    sizes[i] = (width, height);
    ink.add(inkFraction(crop));
    glare.add(glareFraction(crop));
  }
  timings['measure'] = watch.elapsedMilliseconds;
  watch.reset();
  final measured = annotateInk(request.rows, request.targets, ink, glare: glare);
  final selected = selectRereadTargets(measured, request.targets, limit: request.limit);
  final blue = <int, String>{};
  final colour = <int, String>{};
  for (final target in selected) {
    final i = request.targets.indexOf(target);
    final crop = crops[i];
    final size = sizes[i];
    if (crop == null || size == null) continue;
    // Same output size as before: three times the prepared rectangle.
    // Linear, as before: cubic measured ~5x slower for no visible gain.
    final enlarged = img.copyResize(crop, width: size.$1 * 3, height: size.$2 * 3,
      interpolation: img.Interpolation.linear);
    final margin = math.max(4, (size.$2 * 3 * .3).round());
    for (final (variant, image, files) in [
      ('blue', adaptiveBlueContrast(enlarged), blue),
      ('colour', enlarged, colour),
    ]) {
      final padded = img.Image(width: image.width + margin * 2,
        height: image.height + margin * 2, numChannels: 3);
      img.fill(padded, color: img.ColorRgb8(255, 255, 255));
      img.compositeImage(padded, image, dstX: margin, dstY: margin);
      final path = '${request.destination}/cell-$variant-$i.png';
      File(path).writeAsBytesSync(img.encodePng(padded, level: 1));
      files[i] = path;
    }
  }
  timings['crops'] = watch.elapsedMilliseconds;
  return CellCropResult(List.unmodifiable(ink), Map.unmodifiable(blue),
    Map.unmodifiable(colour), native: native, glare: List.unmodifiable(glare),
    timings: Map.unmodifiable(timings));
}
