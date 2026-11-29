import 'package:flutter_test/flutter_test.dart';
import 'package:vision_assistant/services/banknote_tracker.dart';
import 'package:vision_assistant/services/bisaya_number_normalizer.dart';
import 'package:vision_assistant/services/currency_language_controller.dart';
import 'package:vision_assistant/services/currency_model_service.dart';
import 'package:vision_assistant/services/currency_region.dart';
import 'package:vision_assistant/services/currency_safety_evaluator.dart';
import 'package:vision_assistant/services/currency_speech_formatter.dart';
import 'package:vision_assistant/services/mode_transition_controller.dart';
import 'package:vision_assistant/services/php_currency_speech_formatter.dart';
import 'package:vision_assistant/services/speech_service.dart';
import 'package:vision_assistant/services/tagalog_currency_speech_formatter.dart';
import 'package:vision_assistant/services/tagalog_number_normalizer.dart';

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
      expect(ctrl.availableLanguages.map((l) => l.code).toList(), ['ceb-PH', 'fil-PH']);
      expect(spoken.last, contains('Bisaya'));

      // Philippines provides 2 options: Bisaya and Tagalog. Cycling navigates between them:
      expect(ctrl.navigateDown().code, 'fil-PH');
      expect(spoken.last, contains('Tagalog'));
      expect(ctrl.navigateDown().code, 'ceb-PH');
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
      expect(ctrl.availableLanguages.map((l) => l.code).toList(), ['ceb-PH', 'fil-PH']);
      expect(spoken.last, contains('Bisaya'));

      // Philippines provides 2 options: Bisaya and Tagalog. Cycling navigates between them:
      expect(ctrl.navigateDown().code, 'fil-PH');
      expect(spoken.last, contains('Tagalog'));
      expect(ctrl.navigateDown().code, 'ceb-PH');
      expect(spoken.last, contains('Bisaya'));
    });

    test('Selecting a country automatically selects its first language even if closed without voice selection', () {
      String? persistedLang;
      String? persistedCountry;

      // Start in India with Kannada selected
      final ctrl = CurrencyLanguageController(
        initialLanguage: 'kn-IN',
        onPreferenceChanged: (code) => persistedLang = code,
        onCountryPreferenceChanged: (code) => persistedCountry = code,
      );

      expect(ctrl.currentCountry.code, 'IN');
      expect(ctrl.selectedCode, 'kn-IN');

      // User flips card to Country face
      ctrl.flipCard();
      expect(ctrl.popupFace, PopupFace.country);

      // User navigates down to Philippines
      ctrl.navigateCountryDown();
      expect(ctrl.currentCountry.code, 'PH');
      expect(persistedCountry, 'PH');

      // Crucial: first language of Philippines (Bisaya ceb-PH) must be automatically selected immediately!
      expect(ctrl.selectedCode, 'ceb-PH');
      expect(persistedLang, 'ceb-PH');

      // If user lets the widget close without flipping back, country confirmation preserves the preferred first language
      final confirmed = ctrl.confirmCountrySelection();
      expect(confirmed.code, 'ceb-PH');
      expect(ctrl.selectedCode, 'ceb-PH');

      // User can go back to voice selection and choose Tagalog
      ctrl.flipToLanguage();
      expect(ctrl.popupFace, PopupFace.language);
      expect(ctrl.navigateDown().code, 'fil-PH');
      expect(ctrl.selectedCode, 'fil-PH');

      // User flips back to Country and navigates to United States
      ctrl.flipToCountry();
      ctrl.navigateCountryDown(); // jumps PH -> US
      expect(ctrl.currentCountry.code, 'US');
      expect(ctrl.selectedCode, 'en-US'); // First language of US
      expect(persistedLang, 'en-US');

      // User navigates to India
      ctrl.navigateCountryDown(); // jumps US -> IN
      expect(ctrl.currentCountry.code, 'IN');
      expect(ctrl.selectedCode, 'en-IN'); // First language of India
      expect(persistedLang, 'en-IN');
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

  group('Phase 16: Philippine Currency Notes & Coins Mechanism in Tagalog (fil-PH)', () {
    test('TagalogNumberNormalizer converts numbers and ligatures accurately', () {
      expect(TagalogNumberNormalizer.numberToTagalogWords(1), 'isa');
      expect(TagalogNumberNormalizer.numberToTagalogWords(5), 'lima');
      expect(TagalogNumberNormalizer.numberToTagalogWords(10), 'sampu');
      expect(TagalogNumberNormalizer.numberToTagalogWords(20), 'dalawampu');
      expect(TagalogNumberNormalizer.numberToTagalogWords(25), "dalawampu't lima");
      expect(TagalogNumberNormalizer.numberToTagalogWords(50), 'limampu');
      expect(TagalogNumberNormalizer.numberToTagalogWords(100), 'isang daan');
      expect(TagalogNumberNormalizer.numberToTagalogWords(200), 'dalawang daan');
      expect(TagalogNumberNormalizer.numberToTagalogWords(500), 'limang daan');
      expect(TagalogNumberNormalizer.numberToTagalogWords(1000), 'isang libo');

      expect(TagalogNumberNormalizer.withLigature('dalawa'), 'dalawang');
      expect(TagalogNumberNormalizer.withLigature('lima'), 'limang');
      expect(TagalogNumberNormalizer.withLigature('apat'), 'apat na');
      expect(TagalogNumberNormalizer.withLigature('daan'), 'daang');
    });

    test('Tagalog sentimo amount formatting with exact integer math', () {
      expect(
        TagalogCurrencySpeechFormatter.formatSentimoAmountTagalog(25),
        "dalawampu't limang sentimo",
      );
      expect(
        TagalogCurrencySpeechFormatter.formatSentimoAmountTagalog(100),
        'isang piso',
      );
      expect(
        TagalogCurrencySpeechFormatter.formatSentimoAmountTagalog(125),
        "isang piso at dalawampu't limang sentimo",
      );
      expect(
        TagalogCurrencySpeechFormatter.formatSentimoAmountTagalog(50000),
        'limang daang piso',
      );
    });

    test('Formats single Philippine banknotes in Tagalog', () {
      final p20 = CurrencySafetyEvaluator.evaluate([_detPhp('PHP_PAPER_20', 20)]);
      expect(
        CurrencySpeechFormatter.formatAssessment(p20, language: 'fil-PH'),
        'Dalawampung pisong papel.',
      );

      final p50 = CurrencySafetyEvaluator.evaluate([_detPhp('PHP_PAPER_50', 50)]);
      expect(
        CurrencySpeechFormatter.formatAssessment(p50, language: 'fil-PH'),
        'Isang limampung pisong papel.',
      );

      final p100 = CurrencySafetyEvaluator.evaluate([_detPhp('PHP_PAPER_100', 100)]);
      expect(
        CurrencySpeechFormatter.formatAssessment(p100, language: 'fil-PH'),
        'Isang daang pisong papel.',
      );

      final p200 = CurrencySafetyEvaluator.evaluate([_detPhp('PHP_PAPER_200', 200)]);
      expect(
        CurrencySpeechFormatter.formatAssessment(p200, language: 'fil-PH'),
        'Isang dalawang daang pisong papel.',
      );

      final p500 = CurrencySafetyEvaluator.evaluate([_detPhp('PHP_PAPER_500', 500)]);
      expect(
        CurrencySpeechFormatter.formatAssessment(p500, language: 'fil-PH'),
        'Isang limang daang pisong papel.',
      );

      final p1000 = CurrencySafetyEvaluator.evaluate([_detPhp('PHP_PAPER_1000', 1000)]);
      expect(
        CurrencySpeechFormatter.formatAssessment(p1000, language: 'fil-PH'),
        'Isang libong pisong papel.',
      );
    });

    test('Formats Philippine polymer notes and coins in Tagalog', () {
      final poly100 = CurrencySafetyEvaluator.evaluate([_detPhp('PHP_POLYMER_100', 100)]);
      expect(
        CurrencySpeechFormatter.formatAssessment(poly100, language: 'fil-PH'),
        'Isang daang pisong polymer na papel.',
      );

      final poly1000 = CurrencySafetyEvaluator.evaluate([_detPhp('PHP_POLYMER_1000', 1000)]);
      expect(
        CurrencySpeechFormatter.formatAssessment(poly1000, language: 'fil-PH'),
        'Isang libong pisong polymer na papel.',
      );

      final coin1 = CurrencySafetyEvaluator.evaluate([_detPhp('PHP_COIN_1_PISO', 1)]);
      expect(
        CurrencySpeechFormatter.formatAssessment(coin1, language: 'fil-PH'),
        'Isang pisong barya.',
      );

      final coin5 = CurrencySafetyEvaluator.evaluate([_detPhp('PHP_COIN_5_PISO', 5)]);
      expect(
        CurrencySpeechFormatter.formatAssessment(coin5, language: 'fil-PH'),
        'Isang limang pisong barya.',
      );

      final coin10 = CurrencySafetyEvaluator.evaluate([_detPhp('PHP_COIN_10_PISO', 10)]);
      expect(
        CurrencySpeechFormatter.formatAssessment(coin10, language: 'fil-PH'),
        'Isang sampung pisong barya.',
      );

      final coin20 = CurrencySafetyEvaluator.evaluate([_detPhp('PHP_COIN_20_PISO', 20)]);
      expect(
        CurrencySpeechFormatter.formatAssessment(coin20, language: 'fil-PH'),
        'Dalawampung pisong barya.',
      );
    });

    test('Multiple mixed Philippine notes and coins calculate exact confirmed total in Tagalog', () {
      final mixed = CurrencySafetyEvaluator.evaluate([
        _detPhp('PHP_PAPER_500', 500, slot: 0),
        _detPhp('PHP_POLYMER_100', 100, slot: 1),
        _detPhp('PHP_COIN_20_PISO', 20, slot: 2),
        _detPhp('PHP_COIN_5_PISO', 5, slot: 3),
      ]);

      expect(mixed.status, AnnouncementSafetyStatus.confirmedMultiple);
      expect(mixed.isTotalConfirmed, isTrue);

      final spoken = CurrencySpeechFormatter.formatAssessment(mixed, language: 'fil-PH');
      expect(spoken, contains('Kabuuan,'));
      expect(spoken, contains('pisong papel'));
      expect(spoken, contains('polymer na papel'));
      expect(spoken, contains('pisong barya'));
    });

    test('Tagalog safety announcements match parity with Bisaya and Indian models', () {
      // 1. Invalid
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
        CurrencySpeechFormatter.formatAssessment(invalidAssess, language: 'fil-PH'),
        'Hindi wasto',
      );

      // 2. Unrecognised
      final unrecogAssess = CurrencySafetyAssessment(
        status: AnnouncementSafetyStatus.conflictingOrUncertain,
        screenedDetections: const [],
        isTotalConfirmed: false,
        confirmedTotalRupees: null,
        visibleDetectedSumRupees: 0,
        confirmedCount: 0,
        tentativeCount: 1,
        conflictingCount: 0,
        hasUncertainCount: false,
        reasons: const {'UNRECOGNISED_CURRENCY'},
        spokenMessage: 'Unrecognised',
        bannerHeadline: 'UNRECOGNISED',
        bannerSubtitle: 'Unrecognised currency',
      );
      expect(
        CurrencySpeechFormatter.formatAssessment(unrecogAssess, language: 'fil-PH'),
        'Hindi makilala ang pera. Hawakan nang maayos at subukang muli.',
      );

      // 3. Overlapping
      final overlapAssess = CurrencySafetyAssessment(
        status: AnnouncementSafetyStatus.conflictingOrUncertain,
        screenedDetections: const [],
        isTotalConfirmed: false,
        confirmedTotalRupees: null,
        visibleDetectedSumRupees: 0,
        confirmedCount: 0,
        tentativeCount: 0,
        conflictingCount: 2,
        hasUncertainCount: false,
        reasons: const {'OVERLAPPING_BANKNOTES'},
        spokenMessage: 'Overlapping',
        bannerHeadline: 'OVERLAPPING',
        bannerSubtitle: 'Overlapping banknotes',
      );
      expect(
        CurrencySpeechFormatter.formatAssessment(overlapAssess, language: 'fil-PH'),
        'Hindi malinaw o magkapatong ang mga pera. Pakisuyong paghiwa-hiwalayin ang mga ito at subukang muli.',
      );

      // 4. Demonetized note
      final demonetized = CurrencySafetyEvaluator.evaluate([
        _detPhp('PHP_OLD_DEMONETIZED', 0),
      ]);
      expect(
        CurrencySpeechFormatter.formatAssessment(demonetized, language: 'fil-PH'),
        contains('lumang perang papel na hindi na maaaring gamitin'),
      );

      // 5. Empty prompt
      expect(
        CurrencySpeechFormatter.formatEmptyPrompt('fil-PH'),
        'Walang nakitang pera ng Pilipinas. Pakisuyong ilapit nang kaunti.',
      );
    });

    test('Hand-held Philippine coins on open palm or held by fingers confirm reliably', () {
      // Coin on palm with realistic hand confidence 0.56, margin 0.22, and suppressedConflictConf 0.28
      final handHeldCoin = CurrencyDetection(
        classId: 100,
        denomination: 'PHP_COIN_1_PISO',
        value: 1,
        confidence: 0.56,
        classMargin: 0.22,
        suppressedConflictClassName: 'PHP_COIN_5_PISO',
        suppressedConflictConfidence: 0.28,
        x1: 100,
        y1: 100,
        x2: 220,
        y2: 220,
        type: 'coin',
      );

      final assessment = CurrencySafetyEvaluator.evaluate(
        [handHeldCoin],
        candidateMode: true,
        imageWidth: 640,
        imageHeight: 480,
      );

      expect(assessment.status, AnnouncementSafetyStatus.confirmedSingle);
      expect(assessment.screenedDetections.length, 1);
      expect(assessment.reasons.contains('CROSS_CLASS_CONFLICT'), isFalse);
      expect(
        CurrencySpeechFormatter.formatAssessment(assessment, language: 'ceb-PH'),
        'Usa ka piso nga sensilyo.',
      );
      expect(
        CurrencySpeechFormatter.formatAssessment(assessment, language: 'fil-PH'),
        'Isang pisong barya.',
      );
    });

    test('Multiple hand-held Philippine coins and notes confirm and sum accurately', () {
      final coin5 = CurrencyDetection(
        classId: 101,
        denomination: 'PHP_COIN_5_PISO',
        value: 5,
        confidence: 0.55,
        classMargin: 0.20,
        suppressedConflictConfidence: 0.26,
        x1: 50,
        y1: 50,
        x2: 150,
        y2: 150,
        type: 'coin',
      );
      final coin10 = CurrencyDetection(
        classId: 102,
        denomination: 'PHP_COIN_10_PISO',
        value: 10,
        confidence: 0.62,
        classMargin: 0.28,
        x1: 200,
        y1: 50,
        x2: 320,
        y2: 170,
        type: 'coin',
      );

      final assessment = CurrencySafetyEvaluator.evaluate(
        [coin5, coin10],
        candidateMode: true,
        imageWidth: 640,
        imageHeight: 480,
      );

      expect(assessment.status, AnnouncementSafetyStatus.confirmedMultiple);
      expect(assessment.confirmedTotalRupees, 15);
      expect(
        CurrencySpeechFormatter.formatAssessment(assessment, language: 'ceb-PH'),
        contains("Kinatibuk-an, napulo'g lima ka piso"),
      );
      expect(
        CurrencySpeechFormatter.formatAssessment(assessment, language: 'fil-PH'),
        contains('Kabuuan, labinlimang piso'),
      );
    });

    test('Hand-held Philippine banknotes (Paper & Polymer) confirm with edge grip', () {
      final paperNote = CurrencyDetection(
        classId: 200,
        denomination: 'PHP_PAPER_20',
        value: 20,
        confidence: 0.74,
        classMargin: 0.42,
        suppressedConflictConfidence: 0.26,
        x1: 40,
        y1: 100,
        x2: 360,
        y2: 240,
        type: 'banknote',
      );

      final assessNote = CurrencySafetyEvaluator.evaluate(
        [paperNote],
        candidateMode: true,
        imageWidth: 640,
        imageHeight: 480,
      );
      expect(assessNote.status, AnnouncementSafetyStatus.confirmedSingle);
      expect(
        CurrencySpeechFormatter.formatAssessment(assessNote, language: 'ceb-PH'),
        'Usa ka kawhaan ka piso nga papel.',
      );

      final polymerNote = CurrencyDetection(
        classId: 209,
        denomination: 'PHP_POLYMER_1000',
        value: 1000,
        confidence: 0.82,
        classMargin: 0.50,
        suppressedConflictConfidence: 0.27,
        x1: 50,
        y1: 80,
        x2: 380,
        y2: 220,
        type: 'banknote',
      );

      final assessPoly = CurrencySafetyEvaluator.evaluate(
        [polymerNote],
        candidateMode: true,
        imageWidth: 640,
        imageHeight: 480,
      );
      expect(assessPoly.status, AnnouncementSafetyStatus.confirmedSingle);
      expect(
        CurrencySpeechFormatter.formatAssessment(assessPoly, language: 'ceb-PH'),
        'Usa ka libo ka piso nga polymer nga papel.',
      );
      expect(
        CurrencySpeechFormatter.formatAssessment(assessPoly, language: 'fil-PH'),
        'Isang libong pisong polymer na papel.',
      );
    });

    test('Hand-held severely occluded note provides natural uncover guidance', () {
      final occludedAssess = CurrencySafetyAssessment(
        status: AnnouncementSafetyStatus.conflictingOrUncertain,
        screenedDetections: const [],
        isTotalConfirmed: false,
        confirmedTotalRupees: null,
        visibleDetectedSumRupees: 0,
        confirmedCount: 0,
        tentativeCount: 0,
        conflictingCount: 1,
        hasUncertainCount: false,
        reasons: const {'TRUNCATED_OR_OCCLUDED_NOTE'},
        spokenMessage: 'Note covered',
        bannerHeadline: 'NOTE COVERED',
        bannerSubtitle: 'Show full note',
      );

      expect(
        CurrencySpeechFormatter.formatAssessment(occludedAssess, language: 'ceb-PH'),
        'Gitabonan o dili makita ang tibuok kwarta. Palihug ipakita ang tibuok papel nga kwarta.',
      );
      expect(
        CurrencySpeechFormatter.formatAssessment(occludedAssess, language: 'fil-PH'),
        'Natatakpan o hindi buo ang perang papel. Pakisuyong ipakita nang buo ang pera.',
      );
    });

    test('Square background objects (books, monitors, coasters) are never confirmed as notes', () {
      // Aspect ratio 1.05 (almost square like a book or laptop screen)
      final squareObject = CurrencyDetection(
        classId: 200,
        denomination: 'PHP_PAPER_20',
        value: 20,
        confidence: 0.70,
        classMargin: 0.35,
        x1: 100,
        y1: 100,
        x2: 310, // width 210
        y2: 300, // height 200 -> aspect ratio 1.05
        type: 'banknote',
      );

      final assessment = CurrencySafetyEvaluator.evaluate(
        [squareObject],
        candidateMode: true,
        imageWidth: 640,
        imageHeight: 480,
      );

      expect(assessment.status, isNot(AnnouncementSafetyStatus.confirmedSingle));
      expect(assessment.status, AnnouncementSafetyStatus.tentativeSingle);
      expect(assessment.isTotalConfirmed, isFalse);
      expect(assessment.reasons.contains('BANKNOTE_EXTREME_ASPECT_RATIO'), isTrue);
    });

    test('Thin background strips (table edge, door cracks) are never confirmed as notes', () {
      // Long thin strip with aspect ratio 4.0
      final thinStrip = CurrencyDetection(
        classId: 204,
        denomination: 'PHP_PAPER_500',
        value: 500,
        confidence: 0.65,
        classMargin: 0.30,
        x1: 50,
        y1: 100,
        x2: 450, // width 400
        y2: 200, // height 100 -> aspect ratio 4.0
        type: 'banknote',
      );

      final assessment = CurrencySafetyEvaluator.evaluate(
        [thinStrip],
        candidateMode: true,
        imageWidth: 640,
        imageHeight: 480,
      );

      expect(assessment.status, isNot(AnnouncementSafetyStatus.confirmedSingle));
      expect(assessment.isTotalConfirmed, isFalse);
      expect(assessment.reasons.contains('BANKNOTE_EXTREME_ASPECT_RATIO'), isTrue);
    });

    test('Distant tiny background objects (< 1.5% area) are never confirmed as notes', () {
      // Tiny 40x80 box in 640x480 frame -> area 3200 / 307200 = 0.0104 (< 0.015)
      final tinyBackgroundNoise = CurrencyDetection(
        classId: 201,
        denomination: 'PHP_PAPER_50',
        value: 50,
        confidence: 0.62,
        classMargin: 0.25,
        x1: 200,
        y1: 150,
        x2: 280, // width 80
        y2: 190, // height 40 -> area 3200
        type: 'banknote',
      );

      final assessment = CurrencySafetyEvaluator.evaluate(
        [tinyBackgroundNoise],
        candidateMode: true,
        imageWidth: 640,
        imageHeight: 480,
      );

      expect(assessment.status, isNot(AnnouncementSafetyStatus.confirmedSingle));
      expect(assessment.isTotalConfirmed, isFalse);
      expect(assessment.reasons.contains('SMALL_BANKNOTE_AREA'), isTrue);
    });

    test('Weak background hallucinations (< 0.58 conf or < 0.20 margin) are never confirmed as notes', () {
      final weakHallucination = CurrencyDetection(
        classId: 202,
        denomination: 'PHP_PAPER_100',
        value: 100,
        confidence: 0.48, // Below 0.58 threshold
        classMargin: 0.12, // Below 0.20 margin
        x1: 100,
        y1: 100,
        x2: 340, // width 240
        y2: 200, // height 100 -> aspect ratio 2.4
        type: 'banknote',
      );

      final assessment = CurrencySafetyEvaluator.evaluate(
        [weakHallucination],
        candidateMode: true,
        imageWidth: 640,
        imageHeight: 480,
      );

      expect(assessment.status, isNot(AnnouncementSafetyStatus.confirmedSingle));
      expect(assessment.isTotalConfirmed, isFalse);
      expect(assessment.reasons.contains('LOW_CONFIDENCE'), isTrue);
      expect(assessment.reasons.contains('NARROW_CLASS_MARGIN'), isTrue);
    });

    test('BanknoteTracker suppresses single-frame temporal background flickers for PHP', () {
      final singleFrameBlip = CurrencyDetection(
        classId: 200,
        denomination: 'PHP_PAPER_20',
        value: 20,
        confidence: 0.65,
        classMargin: 0.35,
        x1: 100,
        y1: 100,
        x2: 340,
        y2: 200,
        type: 'banknote',
      );

      final tracker = BanknoteTracker(candidateMode: true);

      // Frame 1: Single frame with conf < 0.80 must be tentative (TEMPORAL_WARMUP)
      final res1 = tracker.updateWithSafety([singleFrameBlip], imageWidth: 640, imageHeight: 480);
      expect(res1.activeDetections.first.confirmationState, DetectionConfirmationState.tentative);
      expect(res1.activeDetections.first.uncertaintyReasons.contains('TEMPORAL_WARMUP'), isTrue);

      // Frame 2: Once persisting for 2 frames, temporal warm-up passes
      final res2 = tracker.updateWithSafety([singleFrameBlip], imageWidth: 640, imageHeight: 480);
      expect(res2.activeDetections.first.uncertaintyReasons.contains('TEMPORAL_WARMUP'), isFalse);
      expect(res2.activeDetections.first.confirmationState, DetectionConfirmationState.confirmed);
    });
  });

  group('Tagalog Selector Clip & Persistent Speech Tests', () {
    test('SpeechService maps fil-PH and tl-PH to confirm_tagalog, never confirm_en', () {
      expect(SpeechService.mapLanguageToSelectorClip('fil-PH'), 'confirm_tagalog');
      expect(SpeechService.mapLanguageToSelectorClip('tl-PH'), 'confirm_tagalog');
      expect(SpeechService.mapLanguageToSelectorClip('ceb-PH'), 'confirm_bisaya');
      expect(SpeechService.mapLanguageToSelectorClip('kn-IN'), 'confirm_kn');
      expect(SpeechService.mapLanguageToSelectorClip('hi-IN'), 'confirm_hi');
      expect(SpeechService.mapLanguageToSelectorClip('en-IN'), 'confirm_en');
      expect(SpeechService.mapLanguageToSelectorClip('en-US'), 'confirm_en');
    });

    test('Philippines selector cycles between Bisaya and Tagalog', () {
      final ctrl = CurrencyLanguageController(initialLanguage: 'ceb-PH');
      expect(ctrl.currentCountry.code, 'PH');
      expect(ctrl.availableLanguages.map((l) => l.code).toList(), ['ceb-PH', 'fil-PH']);
      expect(ctrl.selectedCode, 'ceb-PH');

      // Navigate down lands on Tagalog
      final next = ctrl.navigateDown();
      expect(next.code, 'fil-PH');
      expect(next.label, 'Tagalog');
      expect(next.spokenConfirm, 'Tagalog');
      expect(ctrl.selectedCode, 'fil-PH');

      // Navigating up cycles back to Bisaya
      final prev = ctrl.navigateUp();
      expect(prev.code, 'ceb-PH');
      expect(prev.label, 'Bisaya');
    });

    test('restorePreferences keeps fil-PH without resetting to default ceb-PH', () {
      final ctrl = CurrencyLanguageController(initialLanguage: 'en-IN');
      ctrl.restorePreferences(countryCode: 'PH', languageCode: 'fil-PH');

      expect(ctrl.selectedCountryCode, 'PH');
      expect(ctrl.currentCountry.code, 'PH');
      expect(ctrl.selectedCode, 'fil-PH');
      expect(ctrl.selectedOption.label, 'Tagalog');
    });

    test('Tagalog currency speech formats properly in Tagalog instead of Bisaya', () {
      final det100 = _detPhp('PHP_PAPER_100', 100, isPolymer: false);
      final assessment = CurrencySafetyEvaluator.evaluate(
        [det100],
        candidateMode: true,
        imageWidth: 640,
        imageHeight: 480,
      );

      final speechTagalog = CurrencySpeechFormatter.formatAssessment(
        assessment,
        language: 'fil-PH',
      );
      final speechBisaya = CurrencySpeechFormatter.formatAssessment(
        assessment,
        language: 'ceb-PH',
      );

      expect(speechTagalog.toLowerCase(), contains('isang daang'));
      expect(speechTagalog, contains('piso'));
      expect(speechTagalog, isNot(contains('usa ka gatos'))); // Bisaya phrasing
      expect(speechBisaya, contains('usa ka gatos'));
    });
  });
}
