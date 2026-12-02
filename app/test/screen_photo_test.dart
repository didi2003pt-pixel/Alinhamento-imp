import 'dart:io';
import 'package:alignment_center/corghi_reference.dart';
import 'package:alignment_center/ocr_trace.dart';
import 'package:alignment_center/screen_photo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'ocr_trace_test.dart' as trace;

void main() {
  test('table region from recognised labels and numbers, in photograph pixels', () {
    final crop = screenCropFor(trace.samplePage(), .5)!;
    // Sample boxes span roughly x 110..776 and y 334..694 in prepared pixels.
    expect(crop.left, lessThan(220));
    expect(crop.right, greaterThan(1550));
    expect(crop.top, lessThan(668));
    expect(crop.bottom, greaterThan(1388));
    expect(crop.slope.abs(), lessThan(.01));
  });

  test('too little recognised text gives no crop (whole photograph)', () {
    final page = OcrPage('x', [
      trace.single(const OcrBox('Cambagem', 120, 180, 80, 12)),
      trace.single(const OcrBox('+01.00°', 400, 180, 50, 12)),
    ]);
    expect(screenCropFor(page, .5), isNull);
  });

  test('photograph is cropped and straightened without changing its size or digits', () async {
    final folder = await Directory.systemTemp.createTemp('screen-photo-');
    try {
      final source = img.Image(width: 400, height: 300, numChannels: 3);
      img.fill(source, color: img.ColorRgb8(255, 255, 255));
      final file = File('${folder.path}/photo.png')..writeAsBytesSync(img.encodePng(source));
      final bytes = prepareScreenPhoto(ScreenPhotoRequest(file.path,
        crop: const ScreenCrop(50, 40, 350, 240, .05)));
      final out = img.decodeJpg(bytes)!;
      expect(out.width, 300);
      expect(out.height, 200);
      final whole = img.decodeJpg(prepareScreenPhoto(ScreenPhotoRequest(file.path)))!;
      expect(whole.width, 400);
    } finally {
      await folder.delete(recursive: true);
    }
  });
}
