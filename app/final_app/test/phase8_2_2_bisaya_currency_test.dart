import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:vision_assistant/services/auto_flashlight_controller.dart';
import 'package:vision_assistant/services/bisaya_number_normalizer.dart';
import 'package:vision_assistant/services/bisaya_speech_assembler.dart';
import 'package:vision_assistant/services/currency_language_controller.dart';
import 'package:vision_assistant/services/currency_model_service.dart';
import 'package:vision_assistant/services/currency_safety_evaluator.dart';
import 'package:vision_assistant/services/currency_speech_formatter.dart';
import 'package:vision_assistant/services/speech_service.dart';

class _FakeFlutterTts extends FlutterTts {
  final List<String> spoken = [];
  final List<String> setLanguages = [];
  int stopCalls = 0;

  @override
  Future<dynamic> awaitSpeakCompletion(bool awaitCompletion) async => 1;

  @override
  Future<dynamic> setVolume(double volume) async => 1;

  @override
  Future<dynamic> setPitch(double pitch) async => 1;

  @override
  Future<dynamic> setSpeechRate(double rate) async => 1;

  @override
  Future<dynamic> get getDefaultEngine async => 'com.google.android.tts';

  @override
  Future<dynamic> get getVoices async => [
    {
      'name': 'en-in-x-enc-local',
      'locale': 'en-IN',
      'network_required': 'false',
    },
    {
      'name': 'kn-in-x-knd-local',
      'locale': 'kn-IN',
      'network_required': 'false',
    },
    {
      'name': 'hi-in-x-hia-local',
      'locale': 'hi-IN',
      'network_required': 'false',
    },
  ];

  @override
  Future<dynamic> isLanguageAvailable(String language) async =>
      language == 'en-IN' || language == 'kn-IN' || language == 'hi-IN' ? 1 : 0;

  @override
  Future<dynamic> setLanguage(String language) async {
    setLanguages.add(language);
    return 1;
  }

  @override
  Future<dynamic> setVoice(Map<String, String> voice) async => 1;

  @override
  Future<dynamic> speak(String text, {bool focus = false}) async {
    spoken.add(text);
    return 1;
  }

  @override
  Future<dynamic> stop() async {
    stopCalls++;
    return 1;
  }
}

CurrencyDetection _det(
  String denom,
  int val, {
  int slot = 0,
  double conf = 0.92,
  double margin = 0.85,
}) {
  final double x1 = 10.0 + slot * 120.0;
  return CurrencyDetection(
    classId: 0,
    denomination: denom,
    value: val,
    confidence: conf,
    classMargin: margin,
    x1: x1,
    y1: 10,
    x2: x1 + 90,
    y2: 100,
    type: denom.contains('COIN') ? 'coin' : 'banknote',
  );
}

CurrencySafetyAssessment _assess(List<(String, int)> items) =>
    CurrencySafetyEvaluator.evaluate([
      for (int i = 0; i < items.length; i++)
        _det(items[i].$1, items[i].$2, slot: i),
    ], candidateMode: true);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('BisayaNumberNormalizer', () {
    test('Converts all Indian Rupee numbers without digits or Filipino', () {
      expect(BisayaNumberNormalizer.numberToCebuanoWords(0), 'wala');
      expect(BisayaNumberNormalizer.numberToCebuanoWords(1), 'usa');
      expect(BisayaNumberNormalizer.numberToCebuanoWords(2), 'duha');
      expect(BisayaNumberNormalizer.numberToCebuanoWords(5), 'lima');
      expect(BisayaNumberNormalizer.numberToCebuanoWords(10), 'napulo');
      expect(BisayaNumberNormalizer.numberToCebuanoWords(20), 'kawhaan');
      expect(
        BisayaNumberNormalizer.numberToCebuanoWords(27),
        'kawhaan ug pito',
      );
      expect(BisayaNumberNormalizer.numberToCebuanoWords(50), 'kalim-an');
      expect(BisayaNumberNormalizer.numberToCebuanoWords(100), 'usa ka gatos');
      expect(BisayaNumberNormalizer.numberToCebuanoWords(200), 'duha ka gatos');
      expect(BisayaNumberNormalizer.numberToCebuanoWords(400), 'upat ka gatos');
      expect(BisayaNumberNormalizer.numberToCebuanoWords(500), 'lima ka gatos');
      expect(
        BisayaNumberNormalizer.numberToCebuanoWords(620),
        'unom ka gatos ug kawhaan',
      );
      expect(
        BisayaNumberNormalizer.numberToCebuanoWords(1005),
        'usa ka libo ug lima',
      );

      // Ensure 200 never becomes 2000 ("duha ka libo")
      expect(
        BisayaNumberNormalizer.numberToCebuanoWords(200).contains('libo'),
        isFalse,
      );
    });

    test('Formats all currency safety states and mixed totals cleanly', () {
      final empty = _assess([]);
      expect(
        CurrencySpeechFormatter.formatAssessment(empty, language: 'ceb-PH'),
        'Walay kwarta sa Pilipinas nga nakita. Palihug ipaduol pa gamay.',
      );

      final single200 = _assess([('PHP_PAPER_200', 200)]);
      expect(
        CurrencySpeechFormatter.formatAssessment(single200, language: 'ceb-PH'),
        'Usa ka duha ka gatos ka piso nga papel.',
      );

      final single5Coin = _assess([('PHP_COIN_5_PISO', 5)]);
      expect(
        CurrencySpeechFormatter.formatAssessment(
          single5Coin,
          language: 'ceb-PH',
        ),
        'Usa ka lima ka piso nga sensilyo.',
      );

      final two200 = _assess([('PHP_PAPER_200', 200), ('PHP_PAPER_200', 200)]);
      expect(
        CurrencySpeechFormatter.formatAssessment(two200, language: 'ceb-PH'),
        'Duha ka duha ka gatos ka piso nga papel. Kinatibuk-an, upat ka gatos ka piso.',
      );

      final twentyFiveTwo = _assess([
        ('PHP_PAPER_20', 20),
        ('PHP_COIN_5_PISO', 5),
        ('PHP_COIN_1_PISO', 1),
        ('PHP_COIN_1_PISO', 1),
      ]);
      final spoken27 = CurrencySpeechFormatter.formatAssessment(
        twentyFiveTwo,
        language: 'ceb-PH',
      );
      expect(spoken27, contains('Kinatibuk-an, kawhaan ug pito ka piso.'));
      expect(RegExp(r'\d').hasMatch(spoken27), isFalse);

      final tentative = CurrencySafetyEvaluator.evaluate([
        _det('PHP_PAPER_50', 50, conf: 0.36),
      ], candidateMode: true);
      expect(
        CurrencySpeechFormatter.formatAssessment(tentative, language: 'ceb-PH'),
        contains(
          'Posibleng usa ka kalim-an ka piso nga papel, apan dili pa kumpirmado.',
        ),
      );

      // Invalid and unrecognised safety mechanisms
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
        bannerSubtitle: 'Invalid currency',
      );
      expect(
        CurrencySpeechFormatter.formatAssessment(
          invalidAssess,
          language: 'ceb-PH',
        ),
        'Dili balido',
      );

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
        bannerSubtitle: 'Unrecognised note',
      );
      expect(
        CurrencySpeechFormatter.formatAssessment(
          unrecogAssess,
          language: 'ceb-PH',
        ),
        'Wala mailhi nga kwarta. Palihug hupti og tarong ug sulayi pag-usab.',
      );
    });
  });

  group('CurrencyLanguageController with Bisaya & Country Flipping', () {
    test(
      'Supports India 3 languages and Philippines Bisaya with card flip',
      () {
        expect(kCurrencyLanguages.map((l) => l.code).toList(), [
          'en-IN',
          'kn-IN',
          'hi-IN',
          'ceb-PH',
          'fil-PH',
          'en-US',
        ]);
        expect(kCurrencyLanguages.any((l) => l.label == 'Bisaya'), isTrue);
        expect(kCurrencyLanguages.any((l) => l.label == 'Tagalog'), isTrue);

        String? persistedLang;
        String? persistedCountry;
        final ctrl = CurrencyLanguageController(
          initialLanguage: 'en-IN',
          onPreferenceChanged: (code) => persistedLang = code,
          onCountryPreferenceChanged: (code) => persistedCountry = code,
        );

        // 1. In India (default): exactly 3 languages in cyclical order
        expect(ctrl.currentCountry.code, 'IN');
        expect(ctrl.availableLanguages.map((l) => l.code).toList(), [
          'en-IN',
          'kn-IN',
          'hi-IN',
        ]);
        expect(ctrl.navigateDown().code, 'kn-IN');
        expect(ctrl.navigateDown().code, 'hi-IN');
        expect(
          ctrl.navigateDown().code,
          'en-IN',
        ); // Wraps back to English within India!
        expect(ctrl.navigateUp().code, 'hi-IN');

        // 2. Double-press/flip to Country Selection page
        expect(ctrl.popupFace, PopupFace.language);
        ctrl.flipCard();
        expect(ctrl.popupFace, PopupFace.country);

        // 3. Navigate countries using same Volume Up/Down
        expect(ctrl.currentCountry.code, 'IN');
        final nextCountry = ctrl.navigateCountryDown();
        expect(nextCountry.code, 'PH');
        expect(nextCountry.name, 'Philippines');
        expect(persistedCountry, 'PH');

        // 4. Double-press/flip again to confirm Philippines and view its languages
        ctrl.flipCard();
        expect(ctrl.popupFace, PopupFace.language);
        expect(ctrl.currentCountry.code, 'PH');
        expect(ctrl.selectedCode, 'ceb-PH');
        expect(persistedLang, 'ceb-PH');
        expect(ctrl.availableLanguages.map((l) => l.code).toList(), [
          'ceb-PH',
          'fil-PH',
        ]);

        // 5. Restoring with ceb-PH restores Philippines as the country
        final restored = CurrencyLanguageController(initialLanguage: 'ceb-PH');
        expect(restored.currentCountry.code, 'PH');
        expect(restored.selectedCode, 'ceb-PH');
        expect(restored.selectedOption.label, 'Bisaya');
      },
    );
  });

  group('SpeechService Bisaya lazy ONNX integration', () {
    test('Lazy-loads Bisaya only on first ceb-PH request and never falls back on failure', () async {
      final fakeTts = _FakeFlutterTts();
      int initCalls = 0;
      int speakCalls = 0;
      int stopCalls = 0;

      final svc = SpeechService(
        tts: fakeTts,
        bisayaInitFn: () async {
          initCalls++;
          return {'status': 'initialized', 'sampleRate': 16000};
        },
        bisayaSpeakFn: (text, rate) async {
          speakCalls++;
          return 1;
        },
        bisayaStopFn: () async {
          stopCalls++;
          return 1;
        },
      );

      await svc.initialize();
      expect(initCalls, 0);
      expect(svc.languageAvailability.containsKey('ceb-PH'), isFalse);

      await svc.speakText(
        'Usa ka napulo ka rupee nga papel.',
        language: 'ceb-PH',
      );
      expect(initCalls, 1);
      expect(speakCalls, 1);
      expect(fakeTts.spoken, isEmpty);
      expect(svc.selectedVoices['ceb-PH']?['network_required'], 'false');
      expect(svc.selectedVoices['ceb-PH']?['locale'], 'ceb-PH');

      await svc.stop();
      expect(stopCalls, 1);

      // Missing/failed Bisaya init must not substitute Filipino/English into FlutterTts
      final failTts = _FakeFlutterTts();
      final failSvc = SpeechService(
        tts: failTts,
        bisayaInitFn: () async => null,
      );
      await failSvc.initialize();
      await failSvc.speakText('Bisaya', language: 'ceb-PH');
      expect(failSvc.languageAvailability['ceb-PH'], isFalse);
      expect(failTts.setLanguages.contains('fil-PH'), isFalse);
    });

    test('BisayaSpeechAssembler builds exact clip sequences without synthesis delay', () {
      expect(BisayaSpeechAssembler.clipsForNumber(200), [
        'num_2',
        'part_ka',
        'unit_gatos',
      ]);
      expect(BisayaSpeechAssembler.clipsForNumber(27), [
        'tens_20',
        'conj_ug',
        'num_7',
      ]);
      expect(BisayaSpeechAssembler.clipsForAssessment(_assess([])), [
        'prompt_empty',
      ]);
      final mixed = _assess([('INR_20', 20), ('COIN_5', 5), ('COIN_2', 2)]);
      final seq = BisayaSpeechAssembler.clipsForAssessment(mixed);
      expect(
        seq,
        containsAllInOrder([
          'prefix_total',
          'tens_20',
          'conj_ug',
          'num_7',
          'unit_rupee',
        ]),
      );

      // Multiple banknotes + correct total (₱500 + ₱100 + ₱100 = 700)
      final multiNotes = _assess([
        ('PHP_PAPER_500', 500),
        ('PHP_PAPER_100', 100),
        ('PHP_PAPER_100', 100),
      ]);
      expect(
        CurrencySpeechFormatter.formatAssessment(
          multiNotes,
          language: 'ceb-PH',
        ),
        contains('Kinatibuk-an, pito ka gatos ka piso.'),
      );
      expect(
        BisayaSpeechAssembler.clipsForAssessment(multiNotes),
        containsAllInOrder([
          'prefix_total',
          'num_7',
          'part_ka',
          'unit_gatos',
          'unit_rupee',
        ]),
      );

      // Conflicting / uncertain detection
      final conflict = CurrencySafetyEvaluator.evaluate([
        CurrencyDetection(
          classId: 0,
          denomination: 'INR_50',
          value: 50,
          confidence: 0.92,
          classMargin: 0.85,
          x1: 10,
          y1: 10,
          x2: 100,
          y2: 100,
          type: 'banknote',
        ),
        CurrencyDetection(
          classId: 1,
          denomination: 'INR_100',
          value: 100,
          confidence: 0.92,
          classMargin: 0.85,
          x1: 35,
          y1: 10,
          x2: 125,
          y2: 100,
          type: 'banknote',
        ),
      ], candidateMode: true);
      expect(
        BisayaSpeechAssembler.clipsForAssessment(conflict),
        anyOf(equals(['warn_conflict']), equals(['warn_overlap'])),
      );
    });

    test('AutoFlashlightPhrases and SpeechService use explicit flashlight clips, never confirm_bisaya', () async {
      expect(
        AutoFlashlightPhrases.phraseFor(enabled: true, languageCode: 'ceb-PH'),
        'Naka-on ang flashlight.',
      );
      expect(
        AutoFlashlightPhrases.phraseFor(enabled: false, languageCode: 'ceb-PH'),
        'Naka-off ang flashlight.',
      );
      expect(
        AutoFlashlightPhrases.clipsFor(enabled: true, languageCode: 'ceb-PH'),
        ['flashlight_on'],
      );
      expect(
        AutoFlashlightPhrases.clipsFor(enabled: false, languageCode: 'ceb-PH'),
        ['flashlight_off'],
      );
      expect(
        AutoFlashlightPhrases.clipsFor(enabled: true, languageCode: 'en-IN'),
        isNull,
      );

      final fakeTts = _FakeFlutterTts();
      final spokenBisaya = <String>[];
      final svc = SpeechService(
        tts: fakeTts,
        bisayaInitFn: () async => {'status': 'initialized'},
        bisayaSpeakFn: (text, rate) async {
          spokenBisaya.add(text);
          return 1;
        },
      );
      await svc.initialize();
      await svc.enqueueShortAnnouncement(
        'Naka-on ang flashlight.',
        language: 'ceb-PH',
        bisayaClips: const ['flashlight_on'],
      );
      expect(spokenBisaya, ['Naka-on ang flashlight.']);
      expect(fakeTts.spoken, isEmpty);
    });
  });
}
