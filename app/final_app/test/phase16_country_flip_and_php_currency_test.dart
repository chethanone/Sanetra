import 'package:flutter_test/flutter_test.dart';
import 'package:vision_assistant/services/bisaya_number_normalizer.dart';
import 'package:vision_assistant/services/currency_language_controller.dart';
import 'package:vision_assistant/services/currency_model_service.dart';
import 'package:vision_assistant/services/currency_region.dart';
import 'package:vision_assistant/services/currency_safety_evaluator.dart';
import 'package:vision_assistant/services/currency_speech_formatter.dart';
import 'package:vision_assistant/services/mode_transition_controller.dart';
import 'package:vision_assistant/services/php_currency_speech_formatter.dart';

CurrencyDetection _detPhp(
  String denom,
  int val, {
  int slot = 0,
  double conf = 0.94,
  double margin = 0.88,
  bool isPolymer = false,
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
    x2: x1 + 85,
    y2: 95,
    type: denom.contains('COIN') || denom.contains('SENTIMO') ? 'coin' : 'banknote',
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Phase 16: Voice UI Country Selection & 3D Card Flip', () {
    test('India presents exactly 3 languages in cyclic order', () {
      final ctrl = CurrencyLanguageController(initialLanguage: 'en-IN');
      expect(ctrl.currentCountry.code, 'IN');
      expect(ctrl.currentCountry.name, 'India');
      expect(ctrl.availableLanguages.map((l) => l.code).toList(), [
        'en-IN',
        'kn-IN',
        'hi-IN',
      ]);

      // Cycle forward: English -> Kannada -> Hindi -> English
      expect(ctrl.selectedCode, 'en-IN');
      expect(ctrl.navigateDown().code, 'kn-IN');
      expect(ctrl.navigateDown().code, 'hi-IN');
      expect(ctrl.navigateDown().code, 'en-IN');

      // Cycle backward: English -> Hindi -> Kannada -> English
      expect(ctrl.navigateUp().code, 'hi-IN');
      expect(ctrl.navigateUp().code, 'kn-IN');
      expect(ctrl.navigateUp().code, 'en-IN');
    });

    test('Double-press or flipCard flips to Country Selection with voice output', () {
      final spoken = <String>[];
      final ctrl = CurrencyLanguageController(
        initialLanguage: 'en-IN',
        onSpeak: (text, {required language, required interrupt}) async {
          spoken.add('$language: $text');
        },
      );

      expect(ctrl.popupFace, PopupFace.language);
      expect(ctrl.currentCountry.code, 'IN');

      // Flip card to Country Selection
      final face = ctrl.flipCard();
      expect(face, PopupFace.country);
      expect(ctrl.popupFace, PopupFace.country);
      expect(spoken.last, contains('India'));

      // Navigate between India and Philippines
      final country1 = ctrl.navigateCountryDown();
      expect(country1.code, 'PH');
      expect(country1.name, 'Philippines');
      expect(spoken.last, contains('Philippines'));

      final country2 = ctrl.navigateCountryUp();
      expect(country2.code, 'IN');
      expect(country2.name, 'India');
      expect(spoken.last, contains('India'));

      // Navigate to Philippines and flip card to confirm
      ctrl.navigateCountryDown();
      expect(ctrl.currentCountry.code, 'PH');

      // Double-press / flip again confirms Philippines and switches to its language
      final returnFace = ctrl.flipCard();
      expect(returnFace, PopupFace.language);
      expect(ctrl.currentCountry.code, 'PH');
      expect(ctrl.selectedCode, 'ceb-PH');
      expect(ctrl.availableLanguages.map((l) => l.code).toList(), ['ceb-PH']);
      expect(spoken.last, contains('Bisaya'));
    });

    test('Swipe left flips to Country Selection and Swipe right returns to Voice', () {
      final spoken = <String>[];
      final ctrl = CurrencyLanguageController(
        initialLanguage: 'en-IN',
        onSpeak: (text, {required language, required interrupt}) async {
          spoken.add('$language: $text');
        },
      );

      expect(ctrl.popupFace, PopupFace.language);

      // Swipe right while on Language page does not transition
      expect(ctrl.swipeRight(), PopupFace.language);

      // Swipe left on Voice/Language page flips to Country Selection
      final face = ctrl.swipeLeft();
      expect(face, PopupFace.country);
      expect(ctrl.popupFace, PopupFace.country);
      expect(spoken.last, contains('India'));

      // Swipe left while on Country page does not transition
      expect(ctrl.swipeLeft(), PopupFace.country);

      // Navigate to Philippines
      ctrl.navigateCountryDown();
      expect(ctrl.currentCountry.code, 'PH');
      expect(spoken.last, contains('Philippines'));

      // Swipe right on Country page confirms Philippines and returns to Voice
      final returnFace = ctrl.swipeRight();
      expect(returnFace, PopupFace.language);
      expect(ctrl.currentCountry.code, 'PH');
      expect(ctrl.selectedCode, 'ceb-PH');
      expect(ctrl.availableLanguages.map((l) => l.code).toList(), ['ceb-PH']);
      expect(spoken.last, contains('Bisaya'));
    });

    test('Country Selection 4s inactivity auto-reverts to Voice page then closes', () async {
      int countryTimeouts = 0;
      int closeTimeouts = 0;

      final controller = ModeTransitionController(
        selectorInactivityTimeout: const Duration(milliseconds: 50),
        onCountrySelectorTimeout: () {
          countryTimeouts++;
        },
        onSelectorTimeout: () {
          closeTimeouts++;
        },
      );

      // 1. Open popup
      controller.openSelector();
      expect(controller.isSelectorOpen, isTrue);

      // 2. User flips to country selection
      controller.setCountrySelectionOpen(true);
      expect(controller.isCountrySelectionOpen, isTrue);

      // 3. User does not move for timeout duration -> auto-flips back to language page
      await Future<void>.delayed(const Duration(milliseconds: 70));
      expect(countryTimeouts, 1);
      expect(closeTimeouts, 0);
      expect(controller.isCountrySelectionOpen, isFalse);
      expect(controller.isSelectorOpen, isTrue);

      // 4. User still does not move on language page for another 50ms -> closes popup
      await Future<void>.delayed(const Duration(milliseconds: 70));
      expect(closeTimeouts, 1);
      expect(controller.isSelectorOpen, isFalse);
    });

    test('Navigation on Country Selection resets the 4s timer', () async {
      int countryTimeouts = 0;
      final controller = ModeTransitionController(
        selectorInactivityTimeout: const Duration(milliseconds: 80),
        onCountrySelectorTimeout: () {
          countryTimeouts++;
        },
      );

      controller.openSelector();
      controller.setCountrySelectionOpen(true);

      // Wait 50ms then navigate (reset timer)
      await Future<void>.delayed(const Duration(milliseconds: 50));
      controller.resetSelectorTimer();
      expect(countryTimeouts, 0);

      // Wait another 50ms (total 100ms from start, but only 50ms since reset)
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(countryTimeouts, 0);

      // Let timer expire
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(countryTimeouts, 1);
    });
  });

  group('Phase 16: Philippine Currency Notes & Coins Mechanism in Bisaya', () {
    test('Formats Philippine Peso single banknotes in Cebuano', () {
      final p20 = CurrencySafetyEvaluator.evaluate([
        _detPhp('PHP_PAPER_20', 20),
      ]);
      expect(
        CurrencySpeechFormatter.formatAssessment(p20, language: 'ceb-PH'),
        'Usa ka kawhaan ka piso nga papel.',
      );

      final p50 = CurrencySafetyEvaluator.evaluate([
        _detPhp('PHP_PAPER_50', 50),
      ]);
      expect(
        CurrencySpeechFormatter.formatAssessment(p50, language: 'ceb-PH'),
        'Usa ka kalim-an ka piso nga papel.',
      );

      final p100 = CurrencySafetyEvaluator.evaluate([
        _detPhp('PHP_PAPER_100', 100),
      ]);
      expect(
        CurrencySpeechFormatter.formatAssessment(p100, language: 'ceb-PH'),
        'Usa ka usa ka gatos ka piso nga papel.',
      );

      final p200 = CurrencySafetyEvaluator.evaluate([
        _detPhp('PHP_PAPER_200', 200),
      ]);
      expect(
        CurrencySpeechFormatter.formatAssessment(p200, language: 'ceb-PH'),
        'Usa ka duha ka gatos ka piso nga papel.',
      );

      final p500 = CurrencySafetyEvaluator.evaluate([
        _detPhp('PHP_PAPER_500', 500),
      ]);
      expect(
        CurrencySpeechFormatter.formatAssessment(p500, language: 'ceb-PH'),
        'Usa ka lima ka gatos ka piso nga papel.',
      );

      final p1000 = CurrencySafetyEvaluator.evaluate([
        _detPhp('PHP_PAPER_1000', 1000),
      ]);
      expect(
        CurrencySpeechFormatter.formatAssessment(p1000, language: 'ceb-PH'),
        'Usa ka usa ka libo ka piso nga papel.',
      );
    });

    test('Formats Philippine Peso coins and polymer banknotes in Cebuano', () {
      final coin1 = CurrencySafetyEvaluator.evaluate([
        _detPhp('PHP_COIN_1_PISO', 1),
      ]);
      expect(
        CurrencySpeechFormatter.formatAssessment(coin1, language: 'ceb-PH'),
        'Usa ka usa ka piso nga sensilyo.',
      );

      final coin5 = CurrencySafetyEvaluator.evaluate([
        _detPhp('PHP_COIN_5_PISO', 5),
      ]);
      expect(
        CurrencySpeechFormatter.formatAssessment(coin5, language: 'ceb-PH'),
        'Usa ka lima ka piso nga sensilyo.',
      );

      final coin10 = CurrencySafetyEvaluator.evaluate([
        _detPhp('PHP_COIN_10_PISO', 10),
      ]);
      expect(
        CurrencySpeechFormatter.formatAssessment(coin10, language: 'ceb-PH'),
        'Usa ka napulo ka piso nga sensilyo.',
      );

      final coin20 = CurrencySafetyEvaluator.evaluate([
        _detPhp('PHP_COIN_20_PISO', 20),
      ]);
      expect(
        CurrencySpeechFormatter.formatAssessment(coin20, language: 'ceb-PH'),
        'Usa ka kawhaan ka piso nga sensilyo.',
      );

      final sentimo25 = CurrencySafetyEvaluator.evaluate([
        _detPhp('PHP_COIN_025_SENTIMO', 25),
      ]);
      expect(
        CurrencySpeechFormatter.formatAssessment(sentimo25, language: 'ceb-PH'),
        'Usa ka kawhaan ug lima ka sentimo nga sensilyo.',
      );

      final polymer500 = CurrencySafetyEvaluator.evaluate([
        _detPhp('PHP_POLYMER_500', 500),
      ]);
      expect(
        CurrencySpeechFormatter.formatAssessment(polymer500, language: 'ceb-PH'),
        'Usa ka lima ka gatos ka piso nga polymer nga papel.',
      );
    });

    test('Multiple Philippine notes and coins calculate exact confirmed total in piso', () {
      final multi = CurrencySafetyEvaluator.evaluate([
        _detPhp('PHP_PAPER_500', 500, slot: 0),
        _detPhp('PHP_PAPER_100', 100, slot: 1),
        _detPhp('PHP_PAPER_100', 100, slot: 2),
      ]);
      final spoken = CurrencySpeechFormatter.formatAssessment(multi, language: 'ceb-PH');
      expect(spoken, contains('Kinatibuk-an, pito ka gatos ka piso.'));
      expect(spoken, contains('piso nga papel'));
      expect(spoken.contains('rupee'), isFalse);
    });

    test('Philippine currency safety mechanism matches Indian currency for Invalid & Unrecognised', () {
      // Invalid currency -> Dili balido
      final invalidAssess = CurrencySafetyAssessment(
        status: AnnouncementSafetyStatus.conflictingOrUncertain,
        screenedDetections: const [],
        isTotalConfirmed: false,
        confirmedTotalRupees: null,
        visibleDetectedSumRupees: 0,
        confirmedCount: 0,
        tentativeCount: 0,
        conflictingCount: 1,
        hasUncertainCount: false,
        reasons: const {'INVALID_CURRENCY_DETECTED'},
        spokenMessage: 'Invalid',
        bannerHeadline: 'INVALID',
        bannerSubtitle: 'Invalid non-matching currency',
      );
      expect(
        CurrencySpeechFormatter.formatAssessment(invalidAssess, language: 'ceb-PH'),
        'Dili balido',
      );
      expect(
        PhpCurrencySpeechFormatter.formatAssessmentPhp(invalidAssess),
        'Dili balido',
      );

      // Unrecognised currency -> Wala mailhi nga kwarta
      final unrecogAssess = CurrencySafetyAssessment(
        status: AnnouncementSafetyStatus.conflictingOrUncertain,
        screenedDetections: const [],
        isTotalConfirmed: false,
        confirmedTotalRupees: null,
        visibleDetectedSumRupees: 0,
        confirmedCount: 0,
        tentativeCount: 0,
        conflictingCount: 1,
        hasUncertainCount: false,
        reasons: const {'UNRECOGNISED_CURRENCY'},
        spokenMessage: 'Unrecognised currency. Hold steady and try again.',
        bannerHeadline: 'UNRECOGNISED',
        bannerSubtitle: 'Unrecognised currency',
      );
      expect(
        CurrencySpeechFormatter.formatAssessment(unrecogAssess, language: 'ceb-PH'),
        'Wala mailhi nga kwarta. Palihug hupti og tarong ug sulayi pag-usab.',
      );
      expect(
        PhpCurrencySpeechFormatter.formatAssessmentPhp(unrecogAssess),
        'Wala mailhi nga kwarta. Palihug hupti og tarong ug sulayi pag-usab.',
      );

      // Overlapping notes -> Dili klaro o nagpatong ang mga kwarta
      final overlapAssess = CurrencySafetyAssessment(
        status: AnnouncementSafetyStatus.conflictingOrUncertain,
        screenedDetections: const [],
        isTotalConfirmed: false,
        confirmedTotalRupees: null,
        visibleDetectedSumRupees: 0,
        confirmedCount: 0,
        tentativeCount: 0,
        conflictingCount: 2,
        hasUncertainCount: true,
        reasons: const {'OVERLAPPING_BANKNOTES', 'UNCERTAIN_COUNT'},
        spokenMessage: 'Multiple notes overlapping',
        bannerHeadline: 'OVERLAPPING',
        bannerSubtitle: 'Notes overlapping',
      );
      expect(
        CurrencySpeechFormatter.formatAssessment(overlapAssess, language: 'ceb-PH'),
        'Dili klaro o nagpatong ang mga kwarta. Palihug ibulag kini ug sulayi pag-usab.',
      );

      // Demonetized NDS note warning
      final demonetized = CurrencySafetyEvaluator.evaluate([
        _detPhp('PHP_OLD_DEMONETIZED', 0),
      ]);
      expect(
        CurrencySpeechFormatter.formatAssessment(demonetized, language: 'ceb-PH'),
        contains('Karaang kwarta nga dili na magamit'),
      );
    });
  });
}
