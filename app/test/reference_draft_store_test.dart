import 'dart:io';
import 'package:alignment_center/reference_draft_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('draft survives reopening, preserves explicit absence and signed value', () async {
    final dir = await Directory.systemTemp.createTemp('reference-draft-test-');
    try {
      final photo = File('${dir.path}/photo.jpg');
      await photo.writeAsBytes([1]);
      final allowed = {'a', 'b', 'c'};
      final store = ReferenceDraftStore(photo);
      expect(await store.load(allowed), isEmpty);
      await store.save({'a': '-01.75°', 'b': null}, allowed);
      final loaded = await ReferenceDraftStore(photo).load(allowed);
      expect(loaded, {'a': '-01.75°', 'b': null});
      expect(loaded.containsKey('c'), isFalse);
      await expectLater(store.save({'a': '01.75'}, allowed), throwsFormatException);
      expect(await store.load(allowed), loaded);
      await expectLater(store.load({'b'}), throwsFormatException);
      expect(await store.load(allowed), loaded);
      await store.remove();
      expect(await store.load(allowed), isEmpty);
      expect(await photo.exists(), isTrue);
    } finally {
      await dir.delete(recursive: true);
    }
  });
}
