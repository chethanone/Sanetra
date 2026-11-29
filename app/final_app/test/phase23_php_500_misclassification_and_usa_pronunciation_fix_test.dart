import 'package:flutter_test/flutter_test.dart';
import 'package:vision_assistant/services/currency_model_service.dart';
import 'package:vision_assistant/services/currency_safety_evaluator.dart';
import 'package:vision_assistant/services/currency_speech_formatter.dart';
import 'package:vision_assistant/services/ocr/ocr_symbol_normalizer.dart';
import 'package:vision_assistant/services/php_currency_speech_formatter.dart';
import 'package:vision_assistant/services/speech_service.dart';
import 'package:vision_assistant/services/tagalog_currency_speech_formatter.dart';

CurrencyDetection _detNote(
  String denom,
  int val, {
  double conf = 0.85,
  double margin = 0.30,
  int classId = 204,
  double x1 = 100,
  double y1 = 100,
  double x2 = 400,
  double y2 = 250,
}) {
  return CurrencyDetection(
    classId: classId,
    denomination: denom,
    value: val,
    confidence: conf,
    x1: x1,
    y1: y1,
    x2: x2,
    y2: y2,
    classMargin: margin,
    confirmationState: DetectionConfirmationState.confirmed,
  );
}

void main() {
  group('Phase 23: PHP 500 vs 1000 Misclassification & Bisaya "usa" Pronunciation Fixes', () {
    test('1. SpeechService.sanitizeBisayaForTts converts "Usa" and "usa" to "Oosa" and "oosa" to prevent U-S-A acronym spelling', () {
      // 1000 Pesos in Bisaya
      const input1000 = 'Usa ka libo ka piso nga papel.';
      final sanitized1000 = SpeechService.sanitizeBisayaForTts(input1000, language: 'ceb-PH');
      expect(sanitized1000, equals('Oosa ka libo ka piso nga papel.'));
      expect(sanitized1000.contains(RegExp(r'\b[Uu]sa\b')), isFalse);

      // 500 Pesos in Bisaya
      const input500 = 'Usa ka lima ka gatos ka piso nga papel.';
      final sanitized500 = SpeechService.sanitizeBisayaForTts(input500, language: 'ceb-PH');
      expect(sanitized500, equals('Oosa ka lima ka gatos ka piso nga papel.'));
      expect(sanitized500.contains(RegExp(r'\b[Uu]sa\b')), isFalse);

      // 1 Peso Coin in Bisaya
      const input1Coin = 'Usa ka piso nga sensilyo.';
      final sanitized1Coin = SpeechService.sanitizeBisayaForTts(input1Coin, language: 'ceb-PH');
      expect(sanitized1Coin, equals('Oosa ka piso nga sensilyo.'));
      expect(sanitized1Coin.contains(RegExp(r'\b[Uu]sa\b')), isFalse);

      // Total announcement with lowercase 'usa'
      const inputTotal = 'Kinatibuk-an, usa ka libo ug lima ka gatos ka piso.';
      final sanitizedTotal = SpeechService.sanitizeBisayaForTts(inputTotal, language: 'ceb-PH');
      expect(sanitizedTotal, equals('Kinatibuk-an, oosa ka libo ug lima ka gatos ka piso.'));
      expect(sanitizedTotal.contains(RegExp(r'\b[Uu]sa\b')), isFalse);

      // English text with USA must NOT be changed when language is English
      const englishText = 'Manufactured in the USA.';
      final preservedEnglish = SpeechService.sanitizeBisayaForTts(englishText, language: 'en-US');
      expect(preservedEnglish, equals('Manufactured in the USA.'));
    });

    test('2. OcrSymbolNormalizer.expandForSpeech protects Bisaya "usa" without altering English USA', () {
      // Bisaya OCR phrase
      final ocrBisaya = OcrSymbolNormalizer.expandForSpeech('Usa ka lakang paluyo', 'ceb-PH');
      expect(ocrBisaya, contains('Oosa ka lakang'));
      expect(ocrBisaya.contains(RegExp(r'\b[Uu]sa\b')), isFalse);

      // English OCR phrase
      final ocrEnglish = OcrSymbolNormalizer.expandForSpeech('Made in USA', 'en-US');
      expect(ocrEnglish, equals('Made in USA'));
    });

    test('3. Single PHP 500 paper and polymer notes evaluate and format correctly in Bisaya and Tagalog', () {
      final detPaper500 = _detNote('PHP_PAPER_500', 500, conf: 0.85, margin: 0.30, classId: 204);
      final assessPaper = CurrencySafetyEvaluator.evaluate([detPaper500]);
      expect(assessPaper.status, AnnouncementSafetyStatus.confirmedSingle);

      // Bisaya speech formatting
      final bisayaSpoken = CurrencySpeechFormatter.formatAssessment(assessPaper, language: 'ceb-PH');
      expect(bisayaSpoken, contains('lima ka gatos ka piso nga papel'));
      expect(bisayaSpoken.startsWith('Usa ka lima ka gatos'), isTrue);

      // Phonetically sanitized for Android TTS
      final ttsSanitized = SpeechService.sanitizeBisayaForTts(bisayaSpoken, language: 'ceb-PH');
      expect(ttsSanitized.startsWith('Oosa ka lima ka gatos'), isTrue);
      expect(ttsSanitized.contains(RegExp(r'\b[Uu]sa\b')), isFalse);

      // Tagalog speech formatting
      final tagalogSpoken = CurrencySpeechFormatter.formatAssessment(assessPaper, language: 'fil-PH');
      expect(tagalogSpoken, equals('Isang limang daang pisong papel.'));

      // Polymer 500 note
      final detPoly500 = _detNote('PHP_POLYMER_500', 500, conf: 0.85, margin: 0.30, classId: 208);
      final assessPoly = CurrencySafetyEvaluator.evaluate([detPoly500]);
      expect(assessPoly.status, AnnouncementSafetyStatus.confirmedSingle);
      final bisayaPoly = CurrencySpeechFormatter.formatAssessment(assessPoly, language: 'ceb-PH');
      expect(bisayaPoly, contains('polymer nga papel'));
    });

    test('4. Single PHP 1000 paper and polymer notes format correctly and sanitize to Oosa', () {
      final detPaper1000 = _detNote('PHP_PAPER_1000', 1000, conf: 0.88, margin: 0.35, classId: 205);
      final assess1000 = CurrencySafetyEvaluator.evaluate([detPaper1000]);
      expect(assess1000.status, AnnouncementSafetyStatus.confirmedSingle);

      final bisaya1000 = CurrencySpeechFormatter.formatAssessment(assess1000, language: 'ceb-PH');
      expect(bisaya1000, equals('Usa ka libo ka piso nga papel.'));

      // TTS sanitization replaces 'Usa' with 'Oosa' so TTS speaks "oo-sah" instead of "U-S-A"
      final tts1000 = SpeechService.sanitizeBisayaForTts(bisaya1000, language: 'ceb-PH');
      expect(tts1000, equals('Oosa ka libo ka piso nga papel.'));
      expect(tts1000.contains(RegExp(r'\b[Uu]sa\b')), isFalse);

      final tagalog1000 = CurrencySpeechFormatter.formatAssessment(assess1000, language: 'fil-PH');
      expect(tagalog1000, equals('Isang libong pisong papel.'));
    });

    test('5. Multi-note scene (500 + 1000) evaluates correctly with distinct classes and totals', () {
      final n500 = _detNote('PHP_PAPER_500', 500, classId: 204, x1: 50, y1: 50, x2: 300, y2: 200);
      final n1000 = _detNote('PHP_PAPER_1000', 1000, classId: 205, x1: 350, y1: 50, x2: 600, y2: 200);

      final assessMulti = CurrencySafetyEvaluator.evaluate([n500, n1000]);
      expect(assessMulti.status, AnnouncementSafetyStatus.confirmedMultiple);
      expect(assessMulti.screenedDetections.length, equals(2));

      // Bisaya multi-note speech
      final bisayaMulti = CurrencySpeechFormatter.formatAssessment(assessMulti, language: 'ceb-PH');
      expect(bisayaMulti, contains('lima ka gatos ka piso nga papel'));
      expect(bisayaMulti, contains('usa ka libo ka piso nga papel'));
      expect(bisayaMulti, contains('Kinatibuk-an, usa ka libo ug lima ka gatos ka piso.'));

      // Sanitize multi-note text for TTS
      final ttsMulti = SpeechService.sanitizeBisayaForTts(bisayaMulti, language: 'ceb-PH');
      expect(ttsMulti, contains('oosa ka libo ka piso nga papel'));
      expect(ttsMulti, contains('Kinatibuk-an, oosa ka libo ug lima ka gatos ka piso.'));
      expect(ttsMulti.contains(RegExp(r'\b[Uu]sa\b')), isFalse);

      // Tagalog multi-note speech
      final tagalogMulti = CurrencySpeechFormatter.formatAssessment(assessMulti, language: 'fil-PH');
      expect(tagalogMulti, contains('limang daang pisong papel'));
      expect(tagalogMulti, contains('isang libong pisong papel'));
      expect(tagalogMulti, contains('Kabuuan, isang libo at limang daang piso.'));
    });

    test('6. Unified Class IDs and Denominations for PHP 500 and 1000 are bidirectionally canonical', () {
      // 500 Paper
      expect(CurrencyModelService.getDenominationFromClassId(204), equals('PHP_PAPER_500'));
      expect(CurrencyModelService.getValueFromClassId(204), equals(500));
      expect(CurrencyModelService.formatItemDisplayName('PHP_PAPER_500', 500), equals('₱500 Paper Note'));

      // 500 Polymer
      expect(CurrencyModelService.getDenominationFromClassId(208), equals('PHP_POLYMER_500'));
      expect(CurrencyModelService.getValueFromClassId(208), equals(500));
      expect(CurrencyModelService.formatItemDisplayName('PHP_POLYMER_500', 500), equals('₱500 Polymer Note'));

      // 1000 Paper
      expect(CurrencyModelService.getDenominationFromClassId(205), equals('PHP_PAPER_1000'));
      expect(CurrencyModelService.getValueFromClassId(205), equals(1000));
      expect(CurrencyModelService.formatItemDisplayName('PHP_PAPER_1000', 1000), equals('₱1000 Paper Note'));

      // 1000 Polymer
      expect(CurrencyModelService.getDenominationFromClassId(209), equals('PHP_POLYMER_1000'));
      expect(CurrencyModelService.getValueFromClassId(209), equals(1000));
      expect(CurrencyModelService.formatItemDisplayName('PHP_POLYMER_1000', 1000), equals('₱1000 Polymer Note'));
    });
  });
}
