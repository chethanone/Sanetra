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
        'Usa ka gatos ka piso nga papel.',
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
        'Usa ka libo ka piso nga papel.',
      );
    });

    test('Formats Philippine Peso coins and polymer banknotes in Cebuano', () {
      final coin1 = CurrencySafetyEvaluator.evaluate([
        _detPhp('PHP_COIN_1_PISO', 1),
      ]);
      expect(
        CurrencySpeechFormatter.formatAssessment(coin1, language: 'ceb-PH'),
        'Usa ka piso nga sensilyo.',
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
        contains('karaang papel nga kwarta nga dili na magamit'),
      );
    });

    test('Polymer banknotes are classified as banknotes (not coins) and safety-evaluated correctly', () {
      final poly1000 = CurrencyDetection(
        classId: 209,
        denomination: 'PHP_POLYMER_1000',
        value: 1000,
        confidence: 0.95,
        classMargin: 0.90,
        x1: 50,
        y1: 100,
        x2: 350,
        y2: 236, // aspect ratio = (300 / 136) = ~2.2:1 (wide banknote)
        type: 'banknote',
      );

      // Verify detection correctly reports isCoin = false despite classId = 209 (> 6)
      expect(poly1000.isCoin, isFalse);

      final eval = CurrencySafetyEvaluator.evaluate([poly1000]);
      expect(eval.status, AnnouncementSafetyStatus.confirmedSingle);
      expect(eval.reasons.contains('COIN_EXTREME_ASPECT'), isFalse);

      final spoken = CurrencySpeechFormatter.formatAssessment(eval, language: 'ceb-PH');
      expect(spoken, 'Usa ka libo ka piso nga polymer nga papel.');
    });

    test('Mixed multiple currencies (Paper note + Polymer note + Coins) announce and total correctly in Bisaya', () {
      final mixedDetections = [
        CurrencyDetection(
          classId: 204,
          denomination: 'PHP_PAPER_500',
          value: 500,
          confidence: 0.96,
          classMargin: 0.91,
          x1: 20,
          y1: 30,
          x2: 240,
          y2: 130,
          type: 'banknote',
        ),
        CurrencyDetection(
          classId: 207,
          denomination: 'PHP_POLYMER_100',
          value: 100,
          confidence: 0.94,
          classMargin: 0.89,
          x1: 20,
          y1: 150,
          x2: 240,
          y2: 250,
          type: 'banknote',
        ),
        CurrencyDetection(
          classId: 103,
          denomination: 'PHP_COIN_20_PISO',
          value: 20,
          confidence: 0.92,
          classMargin: 0.85,
          x1: 260,
          y1: 50,
          x2: 340,
          y2: 130,
          type: 'coin',
        ),
        CurrencyDetection(
          classId: 101,
          denomination: 'PHP_COIN_5_PISO',
          value: 5,
          confidence: 0.90,
          classMargin: 0.83,
          x1: 260,
          y1: 150,
          x2: 330,
          y2: 220,
          type: 'coin',
        ),
      ];

      // Total: 500 + 100 + 20 + 5 = 625 pesos
      final eval = CurrencySafetyEvaluator.evaluate(mixedDetections);
      expect(eval.status, AnnouncementSafetyStatus.confirmedMultiple);
      expect(eval.isTotalConfirmed, isTrue);
      expect(eval.confirmedTotalRupees, 625);

      final spoken = CurrencySpeechFormatter.formatAssessment(eval, language: 'ceb-PH');
      expect(spoken, contains('lima ka gatos ka piso nga papel'));
      expect(spoken, contains('polymer nga papel'));
      expect(spoken, contains('kawhaan ka piso nga sensilyo'));
      expect(spoken, contains('lima ka piso nga sensilyo'));
      expect(spoken, contains('Kinatibuk-an, unom ka gatos ug kawhaan ug lima ka piso.'));
    });

    test('Overlapping conflicting Philippine notes trigger exact same safety warning as Indian notes', () {
      final overlapping = [
        CurrencyDetection(
          classId: 204,
          denomination: 'PHP_PAPER_500',
          value: 500,
          confidence: 0.88,
          x1: 100,
          y1: 100,
          x2: 300,
          y2: 200,
          type: 'banknote',
        ),
        CurrencyDetection(
          classId: 205,
          denomination: 'PHP_PAPER_1000',
          value: 1000,
          confidence: 0.85,
          x1: 110,
          y1: 105,
          x2: 310,
          y2: 205, // Almost 90% overlap with conflicting class
          type: 'banknote',
        ),
      ];

      final eval = CurrencySafetyEvaluator.evaluate(overlapping);
      expect(eval.status, AnnouncementSafetyStatus.conflictingOrUncertain);
      expect(eval.isTotalConfirmed, isFalse);

      final spoken = CurrencySpeechFormatter.formatAssessment(eval, language: 'ceb-PH');
      expect(
        spoken,
        'Dili klaro o nagpatong ang mga kwarta. Palihug ibulag kini ug sulayi pag-usab.',
      );
    });

    test('Partially held note with occluded edge or low confidence evaluates as tentative to prevent misclassification', () {
      // Partially held note (low confidence / fingers occluding part of note)
      final partialNote = CurrencyDetection(
        classId: 204,
        denomination: 'PHP_PAPER_500',
        value: 500,
        confidence: 0.40, // Below confirmation threshold of 0.45
        classMargin: 0.08, // Narrow margin
        x1: 100,
        y1: 100,
        x2: 250,
        y2: 200,
        type: 'banknote',
        uncertaintyReasons: const ['TRUNCATED_OR_OCCLUDED_NOTE', 'LOW_CONFIDENCE', 'NARROW_CLASS_MARGIN'],
        confirmationState: DetectionConfirmationState.tentative,
      );

      final eval = CurrencySafetyEvaluator.evaluate([partialNote]);
      expect(eval.status, AnnouncementSafetyStatus.tentativeSingle);
      expect(eval.isTotalConfirmed, isFalse);
      expect(eval.reasons, contains('LOW_CONFIDENCE'));
      expect(eval.reasons, contains('NARROW_CLASS_MARGIN'));

      final spoken = CurrencySpeechFormatter.formatAssessment(eval, language: 'ceb-PH');
      expect(spoken, contains('Posibleng usa ka lima ka gatos ka piso nga papel, apan dili pa kumpirmado'));
      expect(spoken, contains('sulayi pag-usab'));
    });

    test('Far-away coin and banknote with small box area evaluates safely', () {
      // Far away small coin (small box area, tentative)
      final farCoin = CurrencyDetection(
        classId: 301,
        denomination: 'PHP_COIN_5_PISO',
        value: 5,
        confidence: 0.50, // Below coin confirm threshold of 0.60
        classMargin: 0.10,
        x1: 100,
        y1: 100,
        x2: 110,
        y2: 110, // Small 10x10 area
        type: 'coin',
        confirmationState: DetectionConfirmationState.tentative,
      );

      final eval = CurrencySafetyEvaluator.evaluate([farCoin], imageWidth: 1000, imageHeight: 1000);
      expect(eval.status, AnnouncementSafetyStatus.tentativeSingle);
      expect(eval.isTotalConfirmed, isFalse);

      final spoken = CurrencySpeechFormatter.formatAssessment(eval, language: 'ceb-PH');
      expect(spoken, contains('Posibleng usa ka lima ka piso nga sensilyo, apan dili pa kumpirmado'));
    });

    test('Near close-up high-confidence Philippine note confirms cleanly without spurious rejection', () {
      final nearNote = CurrencyDetection(
        classId: 209,
        denomination: 'PHP_POLYMER_1000',
        value: 1000,
        confidence: 0.95,
        classMargin: 0.88,
        x1: 20,
        y1: 50,
        x2: 950,
        y2: 600, // Large area near camera
        type: 'banknote',
        confirmationState: DetectionConfirmationState.confirmed,
      );

      final eval = CurrencySafetyEvaluator.evaluate([nearNote], imageWidth: 1000, imageHeight: 1000);
      expect(eval.status, AnnouncementSafetyStatus.confirmedSingle);
      expect(eval.isTotalConfirmed, isTrue);
      expect(eval.confirmedTotalRupees, 1000);

      final spoken = CurrencySpeechFormatter.formatAssessment(eval, language: 'ceb-PH');
      expect(spoken, 'Usa ka libo ka piso nga polymer nga papel.');
    });

    test('Coin resting on banknote in mixed scene confirms both without watermark false-suppression', () {
      final noteUnderneath = CurrencyDetection(
        classId: 204,
        denomination: 'PHP_PAPER_500',
        value: 500,
        confidence: 0.92,
        classMargin: 0.85,
        x1: 50,
        y1: 100,
        x2: 750,
        y2: 500,
        type: 'banknote',
        confirmationState: DetectionConfirmationState.confirmed,
      );
      final coinOnNote = CurrencyDetection(
        classId: 300,
        denomination: 'PHP_COIN_1_PISO',
        value: 1,
        confidence: 0.88,
        classMargin: 0.70,
        x1: 300,
        y1: 250,
        x2: 430,
        y2: 380, // Sits directly inside the note bounding box (area 16,900 / 1,000,000 = 0.0169 >= 0.012)
        type: 'coin',
        confirmationState: DetectionConfirmationState.confirmed,
      );

      final eval = CurrencySafetyEvaluator.evaluate(
        [noteUnderneath, coinOnNote],
        imageWidth: 1000,
        imageHeight: 1000,
      );
      expect(eval.status, AnnouncementSafetyStatus.confirmedMultiple);
      expect(eval.isTotalConfirmed, isTrue);
      expect(eval.confirmedTotalRupees, 501);

      final spoken = CurrencySpeechFormatter.formatAssessment(eval, language: 'ceb-PH');
      expect(spoken, contains('Kinatibuk-an, lima ka gatos ug usa ka piso.'));
    });
  });
}
