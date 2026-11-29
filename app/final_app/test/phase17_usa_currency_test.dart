import 'package:flutter_test/flutter_test.dart';
import 'package:vision_assistant/services/banknote_tracker.dart';
import 'package:vision_assistant/services/currency_language_controller.dart';
import 'package:vision_assistant/services/currency_model_service.dart';
import 'package:vision_assistant/services/currency_region.dart';
import 'package:vision_assistant/services/currency_safety_evaluator.dart';
import 'package:vision_assistant/services/currency_speech_formatter.dart';
import 'package:vision_assistant/services/usd_currency_speech_formatter.dart';

CurrencyDetection _detUsd(
  String denom,
  int val, {
  int slot = 0,
  double conf = 0.94,
  double margin = 0.88,
  double width = 85.0,
  double height = 40.0,
}) {
  final double x1 = 15.0 + slot * 110.0;
  return CurrencyDetection(
    classId: 0,
    denomination: denom,
    value: val,
    confidence: conf,
    classMargin: margin,
    x1: x1,
    y1: 15,
    x2: x1 + width,
    y2: 15 + height,
    type: denom.startsWith('USD_COIN_') ? 'coin' : 'banknote',
  );
}

CurrencySafetyAssessment _assessment({
  required AnnouncementSafetyStatus status,
  required List<CurrencyDetection> screenedDetections,
  int? total,
  Set<String>? reasons,
}) {
  return CurrencySafetyAssessment(
    status: status,
    screenedDetections: screenedDetections,
    isTotalConfirmed: status == AnnouncementSafetyStatus.confirmedSingle ||
        status == AnnouncementSafetyStatus.confirmedMultiple,
    confirmedTotalRupees: total,
    visibleDetectedSumRupees: total ?? 0,
    confirmedCount: screenedDetections.length,
    tentativeCount: 0,
    conflictingCount: 0,
    hasUncertainCount: false,
    reasons: reasons ?? const {},
    spokenMessage: '',
    bannerHeadline: '',
    bannerSubtitle: '',
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Phase 17: Voice UI Country Selection Cycle (IN -> PH -> US -> IN)', () {
    test('Three supported countries exist in expected order', () {
      expect(kCurrencyCountries.length, 3);
      expect(kCurrencyCountries[0].code, 'IN');
      expect(kCurrencyCountries[1].code, 'PH');
      expect(kCurrencyCountries[2].code, 'US');
      expect(kCurrencyCountries[2].name, 'United States');
      expect(kCurrencyCountries[2].defaultLanguage, 'en-US');
    });

    test('Country navigation cycles IN -> PH -> US -> IN and back', () {
      final ctrl = CurrencyLanguageController(initialLanguage: 'en-IN');
      expect(ctrl.currentCountry.code, 'IN');

      // Cycle forward
      expect(ctrl.navigateCountryDown().code, 'PH');
      expect(ctrl.navigateCountryDown().code, 'US');
      expect(ctrl.navigateCountryDown().code, 'IN');

      // Cycle backward
      expect(ctrl.navigateCountryUp().code, 'US');
      expect(ctrl.navigateCountryUp().code, 'PH');
      expect(ctrl.navigateCountryUp().code, 'IN');
    });

    test('3D card flip to US sets English (en-US) and USD region', () {
      final spoken = <String>[];
      final ctrl = CurrencyLanguageController(
        initialLanguage: 'en-IN',
        onSpeak: (text, {required language, required interrupt}) async {
          spoken.add('$language: $text');
        },
      );

      // Flip to country selection
      ctrl.flipCard();
      expect(ctrl.popupFace, PopupFace.country);

      // Navigate to United States
      ctrl.navigateCountryUp(); // jumps IN -> US
      expect(ctrl.currentCountry.code, 'US');
      expect(spoken.last, contains('United States'));

      // Flip back to confirm
      ctrl.flipCard();
      expect(ctrl.popupFace, PopupFace.language);
      expect(ctrl.currentCountry.code, 'US');
      expect(ctrl.selectedCode, 'en-US');
      expect(currencyRegionForLanguage(ctrl.selectedCode), CurrencyRegion.usd);
    });
  });

  group('Phase 17: USD Speech Formatter - Integer Cent Arithmetic', () {
    test('formatCentsAmountEnglish converts cents with zero float roundoff', () {
      expect(UsdCurrencySpeechFormatter.formatCentsAmountEnglish(0), 'zero dollars');
      expect(UsdCurrencySpeechFormatter.formatCentsAmountEnglish(1), 'one cent');
      expect(UsdCurrencySpeechFormatter.formatCentsAmountEnglish(5), 'five cents');
      expect(UsdCurrencySpeechFormatter.formatCentsAmountEnglish(10), 'ten cents');
      expect(UsdCurrencySpeechFormatter.formatCentsAmountEnglish(25), 'twenty-five cents');
      expect(UsdCurrencySpeechFormatter.formatCentsAmountEnglish(50), 'fifty cents');
      expect(UsdCurrencySpeechFormatter.formatCentsAmountEnglish(100), 'one dollar');
      expect(UsdCurrencySpeechFormatter.formatCentsAmountEnglish(101), 'one dollar and one cent');
      expect(UsdCurrencySpeechFormatter.formatCentsAmountEnglish(125), 'one dollar and twenty-five cents');
      expect(UsdCurrencySpeechFormatter.formatCentsAmountEnglish(2000), 'twenty dollars');
      expect(UsdCurrencySpeechFormatter.formatCentsAmountEnglish(2025), 'twenty dollars and twenty-five cents');
      expect(UsdCurrencySpeechFormatter.formatCentsAmountEnglish(10000), 'one hundred dollars');
    });

    test('formatDollarDisplay formats exact dollar strings', () {
      expect(UsdCurrencySpeechFormatter.formatDollarDisplay(100), '\$1');
      expect(UsdCurrencySpeechFormatter.formatDollarDisplay(125), '\$1.25');
      expect(UsdCurrencySpeechFormatter.formatDollarDisplay(2000), '\$20');
      expect(UsdCurrencySpeechFormatter.formatDollarDisplay(2005), '\$20.05');
    });
  });

  group('Phase 17: USD Speech Formatter - Banknotes & Coins', () {
    test('Single circulating banknotes speak natural English names', () {
      final bills = [
        ('USD_1', 1, 'One 1-dollar bill.'),
        ('USD_2', 2, 'One 2-dollar bill.'),
        ('USD_5', 5, 'One 5-dollar bill.'),
        ('USD_10', 10, 'One 10-dollar bill.'),
        ('USD_20', 20, 'One 20-dollar bill.'),
        ('USD_50', 50, 'One 50-dollar bill.'),
        ('USD_100', 100, 'One 100-dollar bill.'),
      ];

      for (final (denom, val, expected) in bills) {
        final d = _detUsd(denom, val);
        final assessment = _assessment(
          status: AnnouncementSafetyStatus.confirmedSingle,
          screenedDetections: [d],
          total: val,
        );
        final speech = UsdCurrencySpeechFormatter.formatAssessmentUsd(assessment);
        expect(speech, expected);
      }
    });

    test('Single circulating coins speak name and cent amount', () {
      final coins = [
        ('USD_COIN_1_CENT', 1, 'One penny, one cent.'),
        ('USD_COIN_5_CENT', 5, 'One nickel, five cents.'),
        ('USD_COIN_10_CENT', 10, 'One dime, ten cents.'),
        ('USD_COIN_25_CENT', 25, 'One quarter, twenty-five cents.'),
        ('USD_COIN_50_CENT', 50, 'One half dollar, fifty cents.'),
        ('USD_COIN_1_DOLLAR', 100, 'One dollar coin, one dollar.'),
      ];

      for (final (denom, val, expected) in coins) {
        final d = _detUsd(denom, val);
        final assessment = _assessment(
          status: AnnouncementSafetyStatus.confirmedSingle,
          screenedDetections: [d],
          total: val,
        );
        final speech = UsdCurrencySpeechFormatter.formatAssessmentUsd(assessment);
        expect(speech, expected);
      }
    });

    test('Multiple same notes announce count and total', () {
      final d1 = _detUsd('USD_20', 20, slot: 0);
      final d2 = _detUsd('USD_20', 20, slot: 1);
      final assessment = _assessment(
        status: AnnouncementSafetyStatus.confirmedMultiple,
        screenedDetections: [d1, d2],
        total: 40,
      );
      final speech = UsdCurrencySpeechFormatter.formatAssessmentUsd(assessment);
      expect(speech, 'Two 20-dollar bills. Total, forty dollars.');
    });

    test('Multiple same coins announce count and total cents', () {
      final d1 = _detUsd('USD_COIN_25_CENT', 25, slot: 0);
      final d2 = _detUsd('USD_COIN_25_CENT', 25, slot: 1);
      final d3 = _detUsd('USD_COIN_25_CENT', 25, slot: 2);
      final assessment = _assessment(
        status: AnnouncementSafetyStatus.confirmedMultiple,
        screenedDetections: [d1, d2, d3],
        total: 75,
      );
      final speech = UsdCurrencySpeechFormatter.formatAssessmentUsd(assessment);
      expect(speech, 'Three quarters. Total, seventy-five cents.');
    });

    test('Mixed notes and coins announce itemized breakdown and dollars/cents total', () {
      final n1 = _detUsd('USD_20', 20, slot: 0);
      final c1 = _detUsd('USD_COIN_25_CENT', 25, slot: 1);
      final assessment = _assessment(
        status: AnnouncementSafetyStatus.confirmedMultiple,
        screenedDetections: [n1, c1],
        total: 2025,
      );
      final speech = UsdCurrencySpeechFormatter.formatAssessmentUsd(assessment);
      expect(speech, 'One 20-dollar bill and one quarter. Total, twenty dollars and twenty-five cents.');
    });

    test('Strict cross-currency isolation: reject INR or PHP when USD is active', () {
      final inrNote = CurrencyDetection(
        classId: 0,
        denomination: 'INR_500',
        value: 500,
        confidence: 0.95,
        x1: 10,
        y1: 10,
        x2: 100,
        y2: 50,
      );
      final assessment = _assessment(
        status: AnnouncementSafetyStatus.confirmedSingle,
        screenedDetections: [inrNote],
        total: 500,
      );
      final speech = UsdCurrencySpeechFormatter.formatAssessmentUsd(assessment);
      expect(speech, 'Not United States currency. Please show US dollar bills or coins.');
    });
  });

  group('Phase 17: CurrencyRegion USD Routing & Allowlist Guard', () {
    test('en-US resolves to CurrencyRegion.usd with dollar symbol', () {
      final region = currencyRegionForLanguage('en-US');
      expect(region, CurrencyRegion.usd);
      expect(currencySymbolForRegion(region), '\$');
    });

    test('All 7 banknotes and 6 coins are allowed in USD region', () {
      const allUsd = [
        'USD_1',
        'USD_2',
        'USD_5',
        'USD_10',
        'USD_20',
        'USD_50',
        'USD_100',
        'USD_COIN_1_CENT',
        'USD_COIN_5_CENT',
        'USD_COIN_10_CENT',
        'USD_COIN_25_CENT',
        'USD_COIN_50_CENT',
        'USD_COIN_1_DOLLAR',
      ];

      for (final denom in allUsd) {
        expect(isDenominationAllowedForRegion(denom, CurrencyRegion.usd), isTrue,
            reason: '$denom should be allowed for USD');
        expect(isDenominationAllowedForRegion(denom, CurrencyRegion.inr), isFalse);
        expect(isDenominationAllowedForRegion(denom, CurrencyRegion.php), isFalse);
      }
    });

    test('filterDetectionsForRegion rejects non-USD detections cleanly', () {
      final mixed = [
        _detUsd('USD_20', 20),
        CurrencyDetection(
          classId: 1,
          denomination: 'PHP_PAPER_100',
          value: 100,
          confidence: 0.90,
          x1: 0,
          y1: 0,
          x2: 10,
          y2: 10,
        ),
        CurrencyDetection(
          classId: 2,
          denomination: 'INR_100',
          value: 100,
          confidence: 0.90,
          x1: 0,
          y1: 0,
          x2: 10,
          y2: 10,
        ),
      ];

      final filtered = filterDetectionsForRegion(mixed, CurrencyRegion.usd);
      expect(filtered.length, 1);
      expect(filtered.first.denomination, 'USD_20');
    });
  });

  group('Phase 17: CurrencySafetyEvaluator USD Calibration', () {
    test('USD summary reports Dollars as unit name for multiple notes', () {
      final d1 = _detUsd('USD_20', 20, slot: 0, conf: 0.95, margin: 0.80, width: 220.0, height: 95.0);
      final d2 = _detUsd('USD_20', 20, slot: 1, conf: 0.95, margin: 0.80, width: 220.0, height: 95.0);
      final assessment = CurrencySafetyEvaluator.evaluate(
        [d1, d2],
        imageWidth: 640,
        imageHeight: 640,
      );
      expect(assessment.spokenMessage, contains('Dollars'));
    });

    test('USD aspect ratio check allows nominal 2.35 aspect ratio', () {
      // 156mm x 66.3mm -> aspect ~2.35. Box width=235, height=100
      final d = _detUsd('USD_20', 20, width: 235.0, height: 100.0, conf: 0.85, margin: 0.40);
      final assessment = CurrencySafetyEvaluator.evaluate(
        [d],
        imageWidth: 640,
        imageHeight: 640,
      );
      expect(assessment.reasons.contains('BANKNOTE_EXTREME_ASPECT_RATIO'), isFalse);
    });

    test('USD aspect ratio rejects square-ish non-note objects (e.g. aspect < 1.20)', () {
      // Square object: 100x100 -> aspect 1.0
      final d = _detUsd('USD_20', 20, width: 100.0, height: 100.0, conf: 0.85, margin: 0.40);
      final assessment = CurrencySafetyEvaluator.evaluate(
        [d],
        imageWidth: 640,
        imageHeight: 640,
      );
      expect(assessment.reasons.contains('BANKNOTE_EXTREME_ASPECT_RATIO'), isTrue);
    });

    test('CurrencyModelService formats USD display and spoken names correctly', () {
      expect(CurrencyModelService.formatItemDisplayName('USD_1', 1), r'$1 Note');
      expect(CurrencyModelService.formatItemDisplayName('USD_20', 20), r'$20 Note');
      expect(CurrencyModelService.formatItemDisplayName('USD_100', 100), r'$100 Note');
      expect(CurrencyModelService.formatItemDisplayName('USD_COIN_25_CENT', 25), '25¢ Coin');
      expect(CurrencyModelService.formatItemDisplayName('USD_COIN_1_DOLLAR', 100), r'$1 Coin');

      expect(CurrencyModelService.formatItemSpokenName('USD_1', 1), '1 Dollar Note');
      expect(CurrencyModelService.formatItemSpokenName('USD_20', 20), '20 Dollar Note');
      expect(CurrencyModelService.formatItemSpokenName('USD_COIN_25_CENT', 25), '25 Cent Coin');
      expect(CurrencyModelService.formatItemSpokenName('USD_COIN_1_DOLLAR', 100), '1 Dollar Coin');
    });

    test('BanknoteTracker tracks USD banknote without converting to INR', () {
      final tracker = BanknoteTracker(candidateMode: true);
      final d1 = _detUsd('USD_50', 50, conf: 0.90, margin: 0.80);
      final tracks1 = tracker.update([d1]);
      expect(tracks1.length, 1);
      expect(tracks1.first.denomination, 'USD_50');
      expect(tracks1.first.value, 50);

      // Frame 2
      final tracks2 = tracker.update([d1]);
      expect(tracks2.length, 1);
      expect(tracks2.first.denomination, 'USD_50');
      expect(tracks2.first.value, 50);
      expect(tracks2.first.isConfirmed, isTrue);
    });
  });
}
