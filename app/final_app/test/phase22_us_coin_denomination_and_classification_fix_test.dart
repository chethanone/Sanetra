import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vision_assistant/services/banknote_tracker.dart';
import 'package:vision_assistant/services/currency_model_service.dart';
import 'package:vision_assistant/services/currency_region.dart';
import 'package:vision_assistant/services/currency_safety_evaluator.dart';
import 'package:vision_assistant/services/currency_speech_formatter.dart';
import 'package:vision_assistant/services/usd_currency_speech_formatter.dart';
import 'package:vision_assistant/widgets/banknote_overlay_painter.dart';

void main() {
  group('Phase 22: US Coin Denomination & Misclassification Fixes', () {
    test('1. Canonical monetary values (cents) and display names for all US coins', () {
      expect(kUsdCentsValues['USD_COIN_1_CENT'], 1);
      expect(kUsdCentsValues['USD_COIN_5_CENT'], 5);
      expect(kUsdCentsValues['USD_COIN_10_CENT'], 10);
      expect(kUsdCentsValues['USD_COIN_25_CENT'], 25);
      expect(kUsdCentsValues['USD_COIN_50_CENT'], 50);
      expect(kUsdCentsValues['USD_COIN_1_DOLLAR'], 100);

      expect(CurrencyModelService.formatItemDisplayName('USD_COIN_1_CENT', 1), '1¢ Coin');
      expect(CurrencyModelService.formatItemDisplayName('USD_COIN_5_CENT', 5), '5¢ Coin');
      expect(CurrencyModelService.formatItemDisplayName('USD_COIN_10_CENT', 10), '10¢ Coin');
      expect(CurrencyModelService.formatItemDisplayName('USD_COIN_25_CENT', 25), '25¢ Coin');
      expect(CurrencyModelService.formatItemDisplayName('USD_COIN_50_CENT', 50), '50¢ Coin');
      expect(CurrencyModelService.formatItemDisplayName('USD_COIN_1_DOLLAR', 100), r'$1 Coin');
    });

    test('2. Unified class ID resolution for USD, PHP, and INR', () {
      // US coins
      expect(CurrencyModelService.getDenominationFromClassId(300), 'USD_COIN_1_CENT');
      expect(CurrencyModelService.getValueFromClassId(300), 1);
      expect(CurrencyModelService.getDenominationFromClassId(301), 'USD_COIN_5_CENT');
      expect(CurrencyModelService.getValueFromClassId(301), 5);
      expect(CurrencyModelService.getDenominationFromClassId(302), 'USD_COIN_10_CENT');
      expect(CurrencyModelService.getValueFromClassId(302), 10);
      expect(CurrencyModelService.getDenominationFromClassId(303), 'USD_COIN_25_CENT');
      expect(CurrencyModelService.getValueFromClassId(303), 25);
      expect(CurrencyModelService.getDenominationFromClassId(304), 'USD_COIN_50_CENT');
      expect(CurrencyModelService.getValueFromClassId(304), 50);
      expect(CurrencyModelService.getDenominationFromClassId(305), 'USD_COIN_1_DOLLAR');
      expect(CurrencyModelService.getValueFromClassId(305), 100);

      // US banknotes
      expect(CurrencyModelService.getDenominationFromClassId(400), 'USD_1');
      expect(CurrencyModelService.getValueFromClassId(400), 1);
      expect(CurrencyModelService.getDenominationFromClassId(405), 'USD_50');
      expect(CurrencyModelService.getValueFromClassId(405), 50);
      expect(CurrencyModelService.getDenominationFromClassId(406), 'USD_100');
      expect(CurrencyModelService.getValueFromClassId(406), 100);
    });

    test('3. CurrencySafetyEvaluator confirms US coins with calibrated conf and margin', () {
      const dime = CurrencyDetection(
        classId: 302,
        denomination: 'USD_COIN_10_CENT',
        value: 10,
        confidence: 0.42,
        classMargin: 0.11,
        x1: 100,
        y1: 100,
        x2: 200,
        y2: 200,
        type: 'coin',
      );

      final assessment = CurrencySafetyEvaluator.evaluate(
        [dime],
        candidateMode: true,
        imageWidth: 640,
        imageHeight: 640,
      );

      expect(assessment.status, AnnouncementSafetyStatus.confirmedSingle);
      expect(assessment.screenedDetections.length, 1);
      expect(assessment.screenedDetections.first.isConfirmed, isTrue);
    });

    test('4. CurrencySafetyEvaluator suppresses weak alternate US coin conflict', () {
      const quarter = CurrencyDetection(
        classId: 303,
        denomination: 'USD_COIN_25_CENT',
        value: 25,
        confidence: 0.48,
        classMargin: 0.12,
        suppressedConflictConfidence: 0.36,
        suppressedConflictClassName: 'USD_COIN_5_CENT',
        x1: 150,
        y1: 150,
        x2: 300,
        y2: 300,
        type: 'coin',
      );

      final assessment = CurrencySafetyEvaluator.evaluate(
        [quarter],
        candidateMode: true,
        imageWidth: 640,
        imageHeight: 640,
      );

      expect(assessment.status, AnnouncementSafetyStatus.confirmedSingle);
      expect(assessment.screenedDetections.first.denomination, 'USD_COIN_25_CENT');
    });

    test('5. BanknoteTracker updates US coin track without class desynchronization', () {
      final tracker = BanknoteTracker(candidateMode: true);

      // Frame 1: Initial detection of Quarter
      const d1 = CurrencyDetection(
        classId: 303,
        denomination: 'USD_COIN_25_CENT',
        value: 25,
        confidence: 0.85,
        x1: 100,
        y1: 100,
        x2: 200,
        y2: 200,
        type: 'coin',
      );
      final res1 = tracker.update([d1]);
      expect(res1.length, 1);
      expect(res1.first.denomination, 'USD_COIN_25_CENT');
      expect(res1.first.value, 25);

      // Frame 2: Sustained Quarter confirmation
      const d2 = CurrencyDetection(
        classId: 303,
        denomination: 'USD_COIN_25_CENT',
        value: 25,
        confidence: 0.88,
        x1: 102,
        y1: 101,
        x2: 202,
        y2: 201,
        type: 'coin',
      );
      final res2 = tracker.update([d2]);
      expect(res2.length, 1);
      expect(res2.first.denomination, 'USD_COIN_25_CENT');
      expect(res2.first.value, 25);
    });

    test('6. US Currency speech correctly itemizes and sums coins and bills', () {
      // Single Quarter
      const quarter = CurrencyDetection(
        classId: 303,
        denomination: 'USD_COIN_25_CENT',
        value: 25,
        confidence: 0.90,
        x1: 100,
        y1: 100,
        x2: 200,
        y2: 200,
        type: 'coin',
      );
      final assess1 = CurrencySafetyEvaluator.evaluate([quarter]);
      final speech1 = CurrencySpeechFormatter.formatAssessment(assess1, language: 'en-US');
      expect(speech1, 'One quarter, twenty-five cents.');

      // Two Quarters and one Dime -> Total 60 cents
      const quarter2 = CurrencyDetection(
        classId: 303,
        denomination: 'USD_COIN_25_CENT',
        value: 25,
        confidence: 0.90,
        x1: 220,
        y1: 100,
        x2: 320,
        y2: 200,
        type: 'coin',
      );
      const dime = CurrencyDetection(
        classId: 302,
        denomination: 'USD_COIN_10_CENT',
        value: 10,
        confidence: 0.92,
        x1: 340,
        y1: 100,
        x2: 410,
        y2: 170,
        type: 'coin',
      );
      final assess2 = CurrencySafetyEvaluator.evaluate([quarter, quarter2, dime]);
      final speech2 = CurrencySpeechFormatter.formatAssessment(assess2, language: 'en-US');
      expect(speech2, contains('Two quarters'));
      expect(speech2, contains('one dime'));
      expect(speech2, contains('Total, sixty cents.'));

      // One 20-dollar bill and one 5-cent nickel -> Total $20.05
      const note20 = CurrencyDetection(
        classId: 404,
        denomination: 'USD_20',
        value: 20,
        confidence: 0.92,
        x1: 50,
        y1: 50,
        x2: 350,
        y2: 250,
        type: 'banknote',
      );
      const nickel = CurrencyDetection(
        classId: 301,
        denomination: 'USD_COIN_5_CENT',
        value: 5,
        confidence: 0.88,
        x1: 380,
        y1: 100,
        x2: 460,
        y2: 180,
        type: 'coin',
      );
      final assess3 = CurrencySafetyEvaluator.evaluate([note20, nickel]);
      final speech3 = CurrencySpeechFormatter.formatAssessment(assess3, language: 'en-US');
      expect(speech3, contains('One 20-dollar bill'));
      expect(speech3, contains('one nickel'));
      expect(speech3, contains('Total, twenty dollars and five cents.'));
    });

    test('7. BanknoteOverlayPainter selects authentic metallic colors for US coins', () {
      final pennyColor = BanknoteOverlayPainter.getColorForValue(1, denomination: 'USD_COIN_1_CENT');
      final nickelColor = BanknoteOverlayPainter.getColorForValue(5, denomination: 'USD_COIN_5_CENT');
      final dimeColor = BanknoteOverlayPainter.getColorForValue(10, denomination: 'USD_COIN_10_CENT');
      final quarterColor = BanknoteOverlayPainter.getColorForValue(25, denomination: 'USD_COIN_25_CENT');
      final dollarCoinColor = BanknoteOverlayPainter.getColorForValue(100, denomination: 'USD_COIN_1_DOLLAR');

      // Copper for Penny
      expect(pennyColor, const Color(0xFFB87333));
      // Silver for Nickel, Dime, Quarter
      expect(nickelColor, const Color(0xFFE0E0E0));
      expect(dimeColor, const Color(0xFFE0E0E0));
      expect(quarterColor, const Color(0xFFE0E0E0));
      // Gold for Dollar Coin
      expect(dollarCoinColor, const Color(0xFFFFD700));
    });
  });
}
