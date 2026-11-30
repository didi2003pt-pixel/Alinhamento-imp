import 'dart:convert';
import 'dart:io';

/// Reads the Helvetica text operators emitted by package:pdf in these fixtures.
/// The test checks the generated pages without a native PDF tool.
List<String> pdfPageText(List<int> bytes) {
  final pdf = latin1.decode(bytes);
  final streamHeaders = RegExp(r'<<([^<>]*)>>stream\n');
  final streamLength = RegExp(r'/Length (\d+)');
  final drawnWords = RegExp(r'\[\(((?:\\.|[^()\\])*)\)\]TJ');
  return [
    for (final header in streamHeaders.allMatches(pdf))
      if (_pageText(bytes, header, streamLength, drawnWords) case final String text)
        text,
  ];
}

String? _pageText(List<int> bytes, RegExpMatch header, RegExp streamLength,
    RegExp drawnWords) {
  final dictionary = header.group(1)!;
  final length = streamLength.firstMatch(dictionary)?.group(1);
  if (length == null) return null;
  final data = bytes.sublist(header.end, header.end + int.parse(length));
  final contents = latin1.decode(dictionary.contains('/FlateDecode')
      ? zlib.decode(data)
      : data);
  final words = drawnWords.allMatches(contents).map((word) => word.group(1)!);
  return words.isEmpty ? null : words.join(' ');
}
