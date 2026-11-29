import 'package:flutter_test/flutter_test.dart';
import 'package:vision_assistant/services/currency_model_service.dart';
import 'package:vision_assistant/services/currency_safety_evaluator.dart';
import 'package:vision_assistant/services/currency_speech_formatter.dart';
import 'package:vision_assistant/services/usd_currency_speech_formatter.dart';
import 'package:vision_assistant/widgets/banknote_overlay_painter.dart';

void main() {
  group('Phase 21: US 50 Dollar Denomination and Note Bounding Box Fix', () {
    test('1. USD_50 note is confirmed and denominated as "One 50-dollar bill."', () {
      const note50 = CurrencyDetection(
        classId: 405,
        denomination: 'USD_50',
        value: 50,
        confidence: 0.95,
        classMargin: 0.40,
        x1: 100,
        y1: 150,
        x2: 540,
        y2: 330,
        type: 'banknote',
      );

      final assessment = CurrencySafetyEvaluator.evaluate(
        [note50],
        candidateMode: true,
        imageWidth: 640,
        imageHeight: 480,
      );

      expect(assessment.status, AnnouncementSafetyStatus.confirmedSingle);
      expect(assessment.isTotalConfirmed, isTrue);
      expect(assessment.screenedDetections.length, 1);
      expect(assessment.screenedDetections.first.denomination, 'USD_50');

      final speech = UsdCurrencySpeechFormatter.formatAssessmentUsd(assessment);
      expect(speech, 'One 50-dollar bill.');
    });

    test('2. Handheld or angled USD_50 note (aspect ~1.10) confirms cleanly without extreme aspect penalty', () {
      const angledNote50 = CurrencyDetection(
        classId: 405,
        denomination: 'USD_50',
        value: 50,
        confidence: 0.88,
        classMargin: 0.35,
        x1: 150,
        y1: 100,
        x2: 480, // width 330
        y2: 400, // height 300 -> aspect ratio 1.10
        type: 'banknote',
      );

      final assessment = CurrencySafetyEvaluator.evaluate(
        [angledNote50],
        candidateMode: true,
        imageWidth: 640,
        imageHeight: 480,
      );

      expect(assessment.status, AnnouncementSafetyStatus.confirmedSingle);
      expect(assessment.isTotalConfirmed, isTrue);
      expect(assessment.reasons.contains('BANKNOTE_EXTREME_ASPECT_RATIO'), isFalse);
      expect(assessment.screenedDetections.first.denomination, 'USD_50');
    });

    test('3. Bounding box floating badge labels \$1, \$2, \$5 as Notes, never as Coins', () {
      const notes = [
        ('USD_1', 1, r'$1 Note'),
        ('USD_2', 2, r'$2 Note'),
        ('USD_5', 5, r'$5 Note'),
        ('USD_10', 10, r'$10 Note'),
        ('USD_20', 20, r'$20 Note'),
        ('USD_50', 50, r'$50 Note'),
        ('USD_100', 100, r'$100 Note'),
      ];

      for (final (denom, val, expectedLabel) in notes) {
        final label = CurrencyModelService.formatItemDisplayName(denom, val);
        expect(label, expectedLabel, reason: '$denom must display as $expectedLabel');
        expect(label.contains('Coin'), isFalse, reason: '$denom must not say Coin');
      }
    });

    test('4. Bounding box floating badge labels coins accurately', () {
      const coins = [
        ('USD_COIN_1_CENT', 1, '1¢ Coin'),
        ('USD_COIN_5_CENT', 5, '5¢ Coin'),
        ('USD_COIN_10_CENT', 10, '10¢ Coin'),
        ('USD_COIN_25_CENT', 25, '25¢ Coin'),
        ('USD_COIN_50_CENT', 50, '50¢ Coin'),
        ('USD_COIN_1_DOLLAR', 100, r'$1 Coin'),
        ('PHP_COIN_1_PISO', 1, '₱1 Coin'),
        ('INR_1_COIN', 1, '₹1 Coin'),
        ('INR_2_COIN', 2, '₹2 Coin'),
        ('INR_5_COIN', 5, '₹5 Coin'),
      ];

      for (final (denom, val, expectedLabel) in coins) {
        final label = CurrencyModelService.formatItemDisplayName(denom, val);
        expect(label, expectedLabel, reason: '$denom must display as $expectedLabel');
      }
    });

    test('5. Overlay color selector does not treat \$1, \$2, \$5 notes as coins', () {
      final note1Color = BanknoteOverlayPainter.getColorForValue(1, denomination: 'USD_1');
      final coin1Color = BanknoteOverlayPainter.getColorForValue(1, denomination: 'USD_COIN_1_CENT');

      // Coin color for 1 cent is copper (0xFFD7CCC8)
      // Note color for USD_1 is banknote cyan/theme color (0xFF00E5FF), NOT copper
      expect(note1Color, isNot(coin1Color));
    });

    test('6. CurrencySpeechFormatter routes USD detections to USD speech even if en-IN is passed', () {
      const note50 = CurrencyDetection(
        classId: 405,
        denomination: 'USD_50',
        value: 50,
        confidence: 0.95,
        classMargin: 0.40,
        x1: 100,
        y1: 150,
        x2: 540,
        y2: 330,
        type: 'banknote',
      );

      final assessment = CurrencySafetyEvaluator.evaluate(
        [note50],
        candidateMode: true,
        imageWidth: 640,
        imageHeight: 480,
      );

      final speech = CurrencySpeechFormatter.formatAssessment(
        assessment,
        language: 'en-IN',
      );

      expect(speech, 'One 50-dollar bill.');
      expect(speech.contains('rupee'), isFalse);
    });

    test('7. Multiple mixed USD bills including \$50 sum accurately into total speech', () {
      const note50 = CurrencyDetection(
        classId: 405,
        denomination: 'USD_50',
        value: 50,
        confidence: 0.95,
        classMargin: 0.40,
        x1: 100,
        y1: 50,
        x2: 500,
        y2: 200,
        type: 'banknote',
      );

      const note20 = CurrencyDetection(
        classId: 404,
        denomination: 'USD_20',
        value: 20,
        confidence: 0.92,
        classMargin: 0.35,
        x1: 100,
        y1: 250,
        x2: 500,
        y2: 400,
        type: 'banknote',
      );

      final assessment = CurrencySafetyEvaluator.evaluate(
        [note50, note20],
        candidateMode: true,
        imageWidth: 640,
        imageHeight: 480,
      );

      final speech = UsdCurrencySpeechFormatter.formatAssessmentUsd(assessment);
      expect(speech, 'One 50-dollar bill and one 20-dollar bill. Total, seventy dollars.');
    });
  });
}
