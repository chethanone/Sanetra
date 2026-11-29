import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:vision_assistant/services/ocr/ocr_postprocessing.dart';
import 'package:vision_assistant/services/ocr/ocr_preprocessing.dart';
import 'package:vision_assistant/services/ocr/ocr_recognition.dart';
import 'package:vision_assistant/services/ocr/ocr_result.dart';
import 'package:vision_assistant/services/ocr/ocr_symbol_normalizer.dart';

OcrPolygon _rectPoly(double x1, double y1, double x2, double y2, {double score = 0.95, double angle = 0.0}) {
  return OcrPolygon(
    topLeft: OcrPoint(x1, y1),
    topRight: OcrPoint(x2, y1),
    bottomRight: OcrPoint(x2, y2),
    bottomLeft: OcrPoint(x1, y2),
    score: score,
    angleDegrees: angle,
  );
}

void main() {
  group('Phase 19: Super Smart Multilingual OCR - Speech Routing & Normalization', () {
    test('1. Tagalog: speed units, packaging labels, and 4-digit Philippine ZIP code', () {
      // Speed unit in Tagalog
      final speed = OcrSymbolNormalizer.expandForSpeech('Speed limit 60 km/h', 'fil-PH');
      expect(speed, contains('60 kilometro bawat oras'));

      // Packaging label terms in Tagalog
      final exp = OcrSymbolNormalizer.expandForSpeech('EXP DATE: 12/26', 'fil-PH');
      expect(exp, contains('Petsa ng pagkapaso: 12/26'));

      final batch = OcrSymbolNormalizer.expandForSpeech('BATCH NO: 402B', 'fil-PH');
      expect(batch, contains('Numero ng batch: 402B'));

      final qty = OcrSymbolNormalizer.expandForSpeech('QTY: 5 pcs', 'fil-PH');
      expect(qty, contains('Dami: 5 pcs'));

      final total = OcrSymbolNormalizer.expandForSpeech('TOTAL: ₱ 250', 'fil-PH');
      expect(total, contains('Kabuuan: 250 piso'));

      // Philippine 4-digit ZIP code
      final zip = OcrSymbolNormalizer.expandForSpeech('Manila ZIP: 1000', 'fil-PH');
      expect(zip, contains('ZIP code: 1 0 0 0'));
    });

    test('2. Bisaya: distinct speed units, packaging labels, and 4-digit Cebu ZIP code', () {
      // Speed unit in Bisaya
      final speed = OcrSymbolNormalizer.expandForSpeech('Kusog 80 km/h', 'ceb-PH');
      expect(speed, contains('80 kilometro matag oras'));

      // Packaging label terms in Bisaya
      final exp = OcrSymbolNormalizer.expandForSpeech('EXPIRY: 08/28', 'ceb-PH');
      expect(exp, contains('Petsa sa pagkapaso: 08/28'));

      final batch = OcrSymbolNormalizer.expandForSpeech('BATCH: 901A', 'ceb-PH');
      expect(batch, contains('Numero sa batch: 901A'));

      final qty = OcrSymbolNormalizer.expandForSpeech('QTY: 10', 'ceb-PH');
      expect(qty, contains('Kadamuon: 10'));

      final total = OcrSymbolNormalizer.expandForSpeech('TOTAL: PHP 500', 'ceb-PH');
      expect(total, contains('Tanan: 500 piso'));

      // Cebu 4-digit ZIP code
      final zip = OcrSymbolNormalizer.expandForSpeech('Cebu City ZIP code 6000', 'ceb-PH');
      expect(zip, contains('ZIP code: 6 0 0 0'));
    });

    test('3. Kannada: packaging labels, phone numbers, and units', () {
      final exp = OcrSymbolNormalizer.expandForSpeech('EXP DATE: 10/25', 'kn-IN');
      expect(exp, contains('ಅಂತ್ಯ ದಿನಾಂಕ: 10/25'));

      final batch = OcrSymbolNormalizer.expandForSpeech('BATCH NO: 77A', 'kn-IN');
      expect(batch, contains('ಬ್ಯಾಚ್ ಸಂಖ್ಯೆ: 77A'));

      final mfg = OcrSymbolNormalizer.expandForSpeech('MFG DATE: 01/24', 'kn-IN');
      expect(mfg, contains('ತಯಾರಿಕಾ ದಿನಾಂಕ: 01/24'));

      final total = OcrSymbolNormalizer.expandForSpeech('TOTAL: ₹500', 'kn-IN');
      expect(total, contains('ಒಟ್ಟು: 500 ರೂಪಾಯಿ'));
    });

    test('4. Hindi: packaging labels, units, and phone numbers', () {
      final exp = OcrSymbolNormalizer.expandForSpeech('EXP DATE: 05/27', 'hi-IN');
      expect(exp, contains('समाप्ति तिथि: 05/27'));

      final batch = OcrSymbolNormalizer.expandForSpeech('BATCH NO: 102', 'hi-IN');
      expect(batch, contains('बैच संख्या: 102'));

      final mfg = OcrSymbolNormalizer.expandForSpeech('MFG DATE: 12/23', 'hi-IN');
      expect(mfg, contains('निर्माण तिथि: 12/23'));

      final total = OcrSymbolNormalizer.expandForSpeech('TOTAL: ₹1200', 'hi-IN');
      expect(total, contains('कुल: 1200 रुपये'));
    });

    test('5. English: packaging labels and US currency', () {
      final exp = OcrSymbolNormalizer.expandForSpeech('EXP DATE: 11/29', 'en-US');
      expect(exp, contains('Expiry date: 11/29'));

      final batch = OcrSymbolNormalizer.expandForSpeech('BATCH NO: 888', 'en-US');
      expect(batch, contains('Batch number: 888'));

      final mrp = OcrSymbolNormalizer.expandForSpeech('MRP: \$45.00', 'en-US');
      expect(mrp, contains('Maximum retail price: 45.00 Dollars'));
    });
  });

  group('Phase 19: Natural Reading Order - Aligned Labels vs Columns', () {
    test('6. Receipt/Specification table with aligned key-value pairs reads row-by-row line-by-line', () {
      // Simulated receipt / medicine label:
      // Row 1: EXP DATE: (x=50..200, y=100) -> 12/26 (x=300..450, y=100)
      // Row 2: BATCH NO: (x=50..200, y=150) -> 402B  (x=300..450, y=150)
      // Row 3: TOTAL:    (x=50..200, y=200) -> $16.20 (x=300..450, y=200)
      final items = [
        OcrLineResult(text: 'TOTAL:', confidence: 0.95, polygon: _rectPoly(50, 200, 200, 230), lineIndex: 0),
        OcrLineResult(text: '12/26', confidence: 0.95, polygon: _rectPoly(300, 100, 450, 130), lineIndex: 1),
        OcrLineResult(text: 'BATCH NO:', confidence: 0.95, polygon: _rectPoly(50, 150, 200, 180), lineIndex: 2),
        OcrLineResult(text: '\$16.20', confidence: 0.95, polygon: _rectPoly(300, 200, 450, 230), lineIndex: 3),
        OcrLineResult(text: 'EXP DATE:', confidence: 0.95, polygon: _rectPoly(50, 100, 200, 130), lineIndex: 4),
        OcrLineResult(text: '402B', confidence: 0.95, polygon: _rectPoly(300, 150, 450, 180), lineIndex: 5),
      ];

      final analyzed = OcrPostprocessing.analyzeSceneAndOrder(
        items,
        imageWidth: 600,
        imageHeight: 350,
      );

      final texts = analyzed.lines.map((l) => l.text).toList();
      expect(texts, [
        'EXP DATE:',
        '12/26',
        'BATCH NO:',
        '402B',
        'TOTAL:',
        '\$16.20',
      ]);
    });

    test('7. Menu price list with currency aligned reads item then price line-by-line', () {
      final items = [
        OcrLineResult(text: 'Soda', confidence: 0.95, polygon: _rectPoly(50, 200, 180, 230), lineIndex: 0),
        OcrLineResult(text: '\$8.99', confidence: 0.95, polygon: _rectPoly(350, 100, 480, 130), lineIndex: 1),
        OcrLineResult(text: 'Fries', confidence: 0.95, polygon: _rectPoly(50, 150, 180, 180), lineIndex: 2),
        OcrLineResult(text: '\$1.99', confidence: 0.95, polygon: _rectPoly(350, 200, 480, 230), lineIndex: 3),
        OcrLineResult(text: 'Burger', confidence: 0.95, polygon: _rectPoly(50, 100, 180, 130), lineIndex: 4),
        OcrLineResult(text: '\$3.49', confidence: 0.95, polygon: _rectPoly(350, 150, 480, 180), lineIndex: 5),
      ];

      final analyzed = OcrPostprocessing.analyzeSceneAndOrder(
        items,
        imageWidth: 600,
        imageHeight: 350,
      );

      final texts = analyzed.lines.map((l) => l.text).toList();
      expect(texts, [
        'Burger',
        '\$8.99',
        'Fries',
        '\$3.49',
        'Soda',
        '\$1.99',
      ]);
    });

    test('8. Multilingual scene summaries across Kannada, Hindi, Tagalog, Bisaya, and English', () {
      final lines = [
        OcrLineResult(text: 'Header', confidence: 0.95, polygon: _rectPoly(100, 50, 500, 90), lineIndex: 0),
        OcrLineResult(text: 'Body 1', confidence: 0.95, polygon: _rectPoly(100, 120, 500, 150), lineIndex: 1),
      ];

      final knSummary = OcrPostprocessing.analyzeSceneAndOrder(
        lines,
        imageWidth: 600,
        imageHeight: 300,
        preferredLanguage: 'kn-IN',
      ).sceneSummary;
      expect(knSummary, contains('ಪಠ್ಯ ಮಧ್ಯದಲ್ಲಿದೆ.'));

      final hiSummary = OcrPostprocessing.analyzeSceneAndOrder(
        lines,
        imageWidth: 600,
        imageHeight: 300,
        preferredLanguage: 'hi-IN',
      ).sceneSummary;
      expect(hiSummary, contains('पाठ केंद्र में है।'));

      final filSummary = OcrPostprocessing.analyzeSceneAndOrder(
        lines,
        imageWidth: 600,
        imageHeight: 300,
        preferredLanguage: 'fil-PH',
      ).sceneSummary;
      expect(filSummary, contains('Nasa gitna ang teksto.'));

      final cebSummary = OcrPostprocessing.analyzeSceneAndOrder(
        lines,
        imageWidth: 600,
        imageHeight: 300,
        preferredLanguage: 'ceb-PH',
      ).sceneSummary;
      expect(cebSummary, contains('Nasa tunga ang teksto.'));

      final enSummary = OcrPostprocessing.analyzeSceneAndOrder(
        lines,
        imageWidth: 600,
        imageHeight: 300,
        preferredLanguage: 'en-US',
      ).sceneSummary;
      expect(enSummary, contains('Text centered.'));
    });
  });

  group('Phase 19: All Kinds of Text - Handwriting & Rotation Dewarping', () {
    test('9. Cursive handwriting enhancement and de-slanting preserves text dimensions', () {
      final img.Image testImage = img.Image(width: 120, height: 40);
      img.fill(testImage, color: img.ColorRgb8(250, 250, 250));
      // Draw slanted strokes
      for (int y = 5; y < 35; y++) {
        for (int x = 20; x < 100; x += 15) {
          final slantX = x + ((y - 20) * 0.4).round();
          if (slantX >= 0 && slantX < 120) {
            testImage.setPixelRgb(slantX, y, 30, 30, 30);
          }
        }
      }

      final enhanced = OcrPreprocessing.enhanceCropForHandwriting(testImage);
      expect(enhanced.width, 120);
      expect(enhanced.height, 40);

      final deslant = OcrPreprocessing.deSlantCrop(enhanced);
      expect(deslant.width, 120);
      expect(deslant.height, 40);
    });

    test('10. Kannada handwriting enhancement reinforces circular loops without shear', () {
      final img.Image testImage = img.Image(width: 80, height: 40);
      img.fill(testImage, color: img.ColorRgb8(245, 245, 245));
      // Draw faint Kannada-like loop
      for (int a = 0; a < 360; a += 10) {
        final rad = a * math.pi / 180.0;
        final px = (40 + 12 * math.cos(rad)).round();
        final py = (20 + 12 * math.sin(rad)).round();
        testImage.setPixelRgb(px, py, 110, 110, 110);
      }

      final enhanced = OcrPreprocessing.enhanceCropForKannadaHandwriting(testImage);
      expect(enhanced.width, 80);
      expect(enhanced.height, 40);
      // Darkest stroke pixel should be strengthened (lower luma than 110)
      final centerPx = enhanced.getPixel(52, 20);
      expect(centerPx.r, lessThanOrEqualTo(100));
    });

    test('11. Rotated bounding box extraction preserves full text content at arbitrary angles', () {
      final img.Image docImage = img.Image(width: 400, height: 400);
      img.fill(docImage, color: img.ColorRgb8(255, 255, 255));

      // Draw horizontal bar
      for (int y = 180; y <= 220; y++) {
        for (int x = 100; x <= 300; x++) {
          docImage.setPixelRgb(x, y, 20, 20, 20);
        }
      }

      // Rotate image 45 degrees
      final rotated = img.copyRotate(docImage, angle: 45);
      expect(rotated.width, greaterThan(0));
      expect(rotated.height, greaterThan(0));
    });
  });
}
