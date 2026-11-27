import 'package:alignment_center/ocr.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Reference database screen is not a measurement result', () {
    final result = OcrResult('CORGHI\nResumo dos dados do banco\nEIXO DIANTEIRO\n+06.20°');
    expect(result.kind, ScreenKind.reference);
    expect(result.canIssueReport, isFalse);
    expect(result.raw, contains('+06.20°'));
  });
  test('Reference detection tolerates spacing, accents and punctuation', () {
    expect(classifyScreen('RESUMO\n DOS DADOS DO BANCO:'), ScreenKind.reference);
    expect(classifyScreen('Ano inicial: Ano final: Diâmetro de Referência: Tolerância -'), ScreenKind.reference);
  });
  test('Unknown results cannot produce a report', () {
    final result = OcrResult('Antes +0.10° Depois -0.02°');
    expect(result.kind, ScreenKind.unverified);
    expect(result.canIssueReport, isFalse);
    expect(result.raw, contains('-0.02°'));
  });
  test('Empty and unreadable text cannot produce a report', () {
    expect(classifyScreen('  \n  '), ScreenKind.empty);
    expect(const OcrResult('').canIssueReport, isFalse);
  });
}
