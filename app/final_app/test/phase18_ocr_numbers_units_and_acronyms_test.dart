import 'package:flutter_test/flutter_test.dart';
import 'package:vision_assistant/services/ocr/ocr_symbol_normalizer.dart';

void main() {
  group('Phase 18: Smart Branch & Acronym Recognition (Fixing "AI millileter" Issue)', () {
    test('1. English: AI-ML is recognized as A I M L, never AI milliliter', () {
      final res1 = OcrSymbolNormalizer.expandForSpeech('Department of AI-ML', 'en-IN');
      expect(res1, contains('A I M L'));
      expect(res1.toLowerCase(), isNot(contains('milliliter')));
      expect(res1.toLowerCase(), isNot(contains('milli')));

      final res2 = OcrSymbolNormalizer.expandForSpeech('B.Tech in AI/ML Engineering', 'en-US');
      expect(res2, contains('A I M L'));
      expect(res2.toLowerCase(), isNot(contains('milliliter')));

      final res3 = OcrSymbolNormalizer.expandForSpeech('Course: AIML & Data Science', 'en-IN');
      expect(res3, contains('A I M L'));
      expect(res3.toLowerCase(), isNot(contains('milliliter')));

      final res4 = OcrSymbolNormalizer.expandForSpeech('Dept of ML', 'en-IN');
      expect(res4, contains('M L'));
      expect(res4.toLowerCase(), isNot(contains('milliliter')));
    });

    test('2. Kannada: AI-ML is translated to fluent Kannada letters ಎ ಐ ಎಂ ಎಲ್', () {
      final res1 = OcrSymbolNormalizer.expandForSpeech('AI-ML ವಿಭಾಗ', 'kn-IN');
      expect(res1, contains('ಎ ಐ ಎಂ ಎಲ್'));
      expect(res1, isNot(contains('ಮಿಲಿಲೀಟರ್')));

      final res2 = OcrSymbolNormalizer.expandForSpeech('AI/ML ಇಂಜಿನಿಯರಿಂಗ್', 'kn-IN');
      expect(res2, contains('ಎ ಐ ಎಂ ಎಲ್'));

      final res3 = OcrSymbolNormalizer.expandForSpeech('AIML ಕೋರ್ಸ್', 'kn-IN');
      expect(res3, contains('ಎ ಐ ಎಂ ಎಲ್'));
    });

    test('3. Hindi: AI-ML is translated to fluent Hindi एआई एमएल', () {
      final res1 = OcrSymbolNormalizer.expandForSpeech('AI-ML विभाग', 'hi-IN');
      expect(res1, contains('एआई एमएल'));
      expect(res1, isNot(contains('मिलीलीटर')));

      final res2 = OcrSymbolNormalizer.expandForSpeech('B.Tech AI/ML', 'hi-IN');
      expect(res2, contains('एआई एमएल'));

      final res3 = OcrSymbolNormalizer.expandForSpeech('AIML कोर्स', 'hi-IN');
      expect(res3, contains('एआई एमएल'));
    });

    test('4. Tagalog & Bisaya: AI-ML is spaced as A I M L', () {
      final resTagalog = OcrSymbolNormalizer.expandForSpeech('Kurso sa AI-ML', 'fil-PH');
      expect(resTagalog, contains('A I M L'));
      expect(resTagalog.toLowerCase(), isNot(contains('milliliter')));

      final resBisaya = OcrSymbolNormalizer.expandForSpeech('Kurso sa AI/ML', 'ceb-PH');
      expect(resBisaya, contains('A I M L'));
      expect(resBisaya.toLowerCase(), isNot(contains('milliliter')));
    });
  });

  group('Phase 18: Smart Units Detection (Preceded by Numbers)', () {
    test('5. Volume ml only expands when preceded by numbers', () {
      // With number -> milliliters
      expect(OcrSymbolNormalizer.expandForSpeech('500ml syrup', 'en-IN'), contains('500 milliliters syrup'));
      expect(OcrSymbolNormalizer.expandForSpeech('250 ml water', 'en-IN'), contains('250 milliliters water'));
      expect(OcrSymbolNormalizer.expandForSpeech('500ml ಸಿರಪ್', 'kn-IN'), contains('500 ಮಿಲಿಲೀಟರ್ ಸಿರಪ್'));
      expect(OcrSymbolNormalizer.expandForSpeech('500ml सिरप', 'hi-IN'), contains('500 मिलीलीटर सिरप'));

      // Without number -> NOT milliliters
      final branch = OcrSymbolNormalizer.expandForSpeech('AI-ML branch', 'en-IN');
      expect(branch.toLowerCase(), isNot(contains('milliliter')));
    });

    test('6. Weight, Distance, Speed, Time, Electrical & Storage units expand correctly', () {
      expect(OcrSymbolNormalizer.expandForSpeech('10kg rice', 'en-IN'), contains('10 kilograms rice'));
      expect(OcrSymbolNormalizer.expandForSpeech('10kg ಅಕ್ಕಿ', 'kn-IN'), contains('10 ಕಿಲೋಗ್ರಾಂ ಅಕ್ಕಿ'));
      expect(OcrSymbolNormalizer.expandForSpeech('10kg चावल', 'hi-IN'), contains('10 किलोग्राम चावल'));

      expect(OcrSymbolNormalizer.expandForSpeech('500mg paracetamol', 'en-IN'), contains('500 milligrams paracetamol'));
      expect(OcrSymbolNormalizer.expandForSpeech('500mg ಮಾತ್ರೆ', 'kn-IN'), contains('500 ಮಿಲಿಗ್ರಾಂ ಮಾತ್ರೆ'));

      expect(OcrSymbolNormalizer.expandForSpeech('5km run', 'en-IN'), contains('5 kilometers run'));
      expect(OcrSymbolNormalizer.expandForSpeech('60 km/h speed', 'en-IN'), contains('60 kilometers per hour speed'));

      expect(OcrSymbolNormalizer.expandForSpeech('220V power', 'en-IN'), contains('220 volts power'));
      expect(OcrSymbolNormalizer.expandForSpeech('50Hz', 'en-IN'), contains('50 hertz'));
      expect(OcrSymbolNormalizer.expandForSpeech('16GB RAM', 'en-IN'), contains('16 gigabytes RAM'));
    });
  });

  group('Phase 18: Contact & Phone Numbers (No Billions)', () {
    test('7. Explicit mobile labels format into spaced digit groups', () {
      final res = OcrSymbolNormalizer.expandForSpeech('Mob: 9876543210', 'en-IN');
      expect(res, contains('Mobile: 9 8 7 6 5, 4 3 2 1 0'));
      expect(res.toLowerCase(), isNot(contains('billion')));

      final resKn = OcrSymbolNormalizer.expandForSpeech('Mob: 9876543210', 'kn-IN');
      expect(resKn, contains('ಮೊಬೈಲ್ ಸಂಖ್ಯೆ: ಒಂಬತ್ತು ಎಂಟು ಏಳು ಆರು ಐದು, ನಾಲ್ಕು ಮೂರು ಎರಡು ಒಂದು ಸೊನ್ನೆ'));

      final resHi = OcrSymbolNormalizer.expandForSpeech('Mob: 9876543210', 'hi-IN');
      expect(resHi, contains('मोबाइल नंबर: नौ आठ सात छह पाँच, चार तीन दो एक शून्य'));
    });

    test('8. Standalone 10-digit Indian phone numbers format as contact numbers without billions', () {
      final res = OcrSymbolNormalizer.expandForSpeech('Call us at 9845012345 today', 'en-IN');
      expect(res, contains('9 8 4 5 0, 1 2 3 4 5'));
      expect(res.toLowerCase(), isNot(contains('billion')));
    });

    test('9. International phone numbers (+91, +1, +63) format correctly', () {
      final resIn = OcrSymbolNormalizer.expandForSpeech('+91 98765 43210', 'en-IN');
      expect(resIn, contains('plus 9 1, 9 8 7 6 5, 4 3 2 1 0'));

      final resUs = OcrSymbolNormalizer.expandForSpeech('+1 (555) 123-4567', 'en-US');
      expect(resUs, contains('plus 1, 5 5 5, 1 2 3, 4 5 6 7'));

      final resPh = OcrSymbolNormalizer.expandForSpeech('+63 917 123 4567', 'fil-PH');
      expect(resPh, contains('plus 6 3, 9 1 7, 1 2 3, 4 5 6 7'));

      final resTollFree = OcrSymbolNormalizer.expandForSpeech('1800-111-2222', 'en-IN');
      expect(resTollFree, contains('1 8 0 0, 1 1 1, 2 2 2 2'));
    });
  });

  group('Phase 18: PIN, ZIP, and Postal Codes (Digit-by-Digit, No Billions)', () {
    test('10. Explicit PIN code labels format digit-by-digit', () {
      final res = OcrSymbolNormalizer.expandForSpeech('PIN: 560001', 'en-IN');
      expect(res, contains('PIN code: 5 6 0, 0 0 1'));
      expect(res.toLowerCase(), isNot(contains('thousand')));

      final resKn = OcrSymbolNormalizer.expandForSpeech('PIN: 560001', 'kn-IN');
      expect(resKn, contains('ಪಿನ್ ಕೋಡ್: ಐದು ಆರು ಸೊನ್ನೆ, ಸೊನ್ನೆ ಸೊನ್ನೆ ಒಂದು'));

      final resHi = OcrSymbolNormalizer.expandForSpeech('PIN: 560001', 'hi-IN');
      expect(resHi, contains('पिन कोड: पाँच छह शून्य, शून्य शून्य एक'));
    });

    test('11. Address context with city/state formats PIN code digit-by-digit', () {
      final res = OcrSymbolNormalizer.expandForSpeech('Bengaluru - 560001', 'en-IN');
      expect(res, contains('PIN code: 5 6 0, 0 0 1'));

      final resKn = OcrSymbolNormalizer.expandForSpeech('Bengaluru - 560001', 'kn-IN');
      expect(resKn, contains('ಪಿನ್ ಕೋಡ್: ಐದು ಆರು ಸೊನ್ನೆ, ಸೊನ್ನೆ ಸೊನ್ನೆ ಒಂದು'));
    });

    test('12. US ZIP code and Philippine Postal code format digit-by-digit', () {
      final resZip = OcrSymbolNormalizer.expandForSpeech('Zip code: 90210', 'en-US');
      expect(resZip, contains('ZIP code: 9 0 2 1 0'));

      final resPostal = OcrSymbolNormalizer.expandForSpeech('Postal code: 1000', 'fil-PH');
      expect(resPostal, contains('Postal code: 1 0 0 0'));
    });
  });

  group('Phase 18: Multi-Language Philippine Currency & Symbols', () {
    test('13. Philippine Peso (₱ / PHP) expands to piso in Tagalog and Bisaya', () {
      expect(OcrSymbolNormalizer.expandForSpeech('Halaga: ₱500', 'fil-PH'), contains('500 piso'));
      expect(OcrSymbolNormalizer.expandForSpeech('Bayad: PHP 100', 'ceb-PH'), contains('100 piso'));
    });
  });
}
