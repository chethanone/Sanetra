import 'dart:async';

/// Represents a selectable currency voice language in the selector popup.
class CurrencyLanguageOption {
  const CurrencyLanguageOption({
    required this.code,
    required this.label,
    required this.spokenConfirm,
  });

  final String code;
  final String label;
  final String spokenConfirm;
}

/// Represents a supported country region in the voice selector popup.
class CurrencyCountryOption {
  const CurrencyCountryOption({
    required this.code,
    required this.name,
    required this.spokenName,
    required this.flag,
    required this.languages,
    required this.defaultLanguage,
  });

  final String code;
  final String name;
  final String spokenName;
  final String flag;
  final List<CurrencyLanguageOption> languages;
  final String defaultLanguage;
}

/// Indian subcontinent languages (3 languages: English, Kannada, Hindi).
const List<CurrencyLanguageOption> kIndianLanguages = [
  CurrencyLanguageOption(
    code: 'en-IN',
    label: 'English',
    spokenConfirm: 'English',
  ),
  CurrencyLanguageOption(code: 'kn-IN', label: 'ಕನ್ನಡ', spokenConfirm: 'ಕನ್ನಡ'),
  CurrencyLanguageOption(
    code: 'hi-IN',
    label: 'हिन्दी',
    spokenConfirm: 'हिन्दी',
  ),
];

/// Philippine archipelago languages (Bisaya and Tagalog).
const List<CurrencyLanguageOption> kPhilippineLanguages = [
  CurrencyLanguageOption(
    code: 'ceb-PH',
    label: 'Bisaya',
    spokenConfirm: 'Bisaya',
  ),
  CurrencyLanguageOption(
    code: 'fil-PH',
    label: 'Tagalog',
    spokenConfirm: 'Tagalog',
  ),
];

/// United States languages (English).
const List<CurrencyLanguageOption> kUsaLanguages = [
  CurrencyLanguageOption(
    code: 'en-US',
    label: 'English',
    spokenConfirm: 'English',
  ),
];

/// Supported country regions: 1. India, 2. Philippines, 3. United States.
const List<CurrencyCountryOption> kCurrencyCountries = [
  CurrencyCountryOption(
    code: 'IN',
    name: 'India',
    spokenName: 'India',
    flag: '🇮🇳',
    languages: kIndianLanguages,
    defaultLanguage: 'en-IN',
  ),
  CurrencyCountryOption(
    code: 'PH',
    name: 'Philippines',
    spokenName: 'Philippines',
    flag: '🇵🇭',
    languages: kPhilippineLanguages,
    defaultLanguage: 'ceb-PH',
  ),
  CurrencyCountryOption(
    code: 'US',
    name: 'United States',
    spokenName: 'United States',
    flag: '🇺🇸',
    languages: kUsaLanguages,
    defaultLanguage: 'en-US',
  ),
];

/// Combined list of all supported currency languages across all countries.
const List<CurrencyLanguageOption> kCurrencyLanguages = [
  ...kIndianLanguages,
  ...kPhilippineLanguages,
  ...kUsaLanguages,
];

/// Faces of the voice selector pop-up widget.
enum PopupFace { language, country }

/// Callback signature for speaking a language announcement with interrupt support.
typedef LanguageSpeakCallback = Future<void> Function(
  String text, {
  required String language,
  required bool interrupt,
});

/// Callback signature for immediate preemptive selector announcements with
/// generation/token tracking and key-to-speech latency instrumentation.
typedef PreemptLanguageSpeakCallback = Future<void> Function(
  String text, {
  required String language,
  required int generationId,
  int keyAgeMs,
  int? stateUpdateOffsetMs,
});

/// Callback signature for cancelling any active/outdated language announcement.
typedef LanguageStopCallback = Future<void> Function();

/// Manages currency language and country selection, Volume Up/Down navigation,
/// 3D card flip transitions between language and country views, and immediate
/// epoch-guarded spoken announcements without debounce.
class CurrencyLanguageController {
  CurrencyLanguageController({
    String initialLanguage = 'en-IN',
    String? initialCountry,
    this.onSpeak,
    this.onPreemptSpeak,
    this.onStopSpeech,
    this.onPreferenceChanged,
    this.onCountryPreferenceChanged,
  }) : _selectedCountryCode =
           initialCountry ?? countryForLanguage(initialLanguage),
       _selectedCode = _resolveInitialLanguage(
         initialLanguage,
         initialCountry ?? countryForLanguage(initialLanguage),
       );

  static String _resolveInitialLanguage(
    String initialLang,
    String countryCode,
  ) {
    final countryOpt = kCurrencyCountries.firstWhere(
      (c) => c.code == countryCode,
      orElse: () => kCurrencyCountries.first,
    );
    if (countryOpt.languages.any((l) => l.code == initialLang)) {
      return initialLang;
    }
    return countryOpt.languages.first.code;
  }

  String _selectedCode;
  String _selectedCountryCode;
  int _announcementEpoch = 0;
  PopupFace _popupFace = PopupFace.language;

  final LanguageSpeakCallback? onSpeak;
  final PreemptLanguageSpeakCallback? onPreemptSpeak;
  final LanguageStopCallback? onStopSpeech;
  final void Function(String code)? onPreferenceChanged;
  final void Function(String countryCode)? onCountryPreferenceChanged;

  String get selectedCode => _selectedCode;
  String get selectedCountryCode => _selectedCountryCode;
  PopupFace get popupFace => _popupFace;
  int get announcementGenerationId => _announcementEpoch;

  static String countryForLanguage(String langCode) {
    if (langCode == 'en-US') return 'US';
    if (langCode == 'ceb-PH' || langCode == 'fil-PH' || langCode == 'tl-PH')
      return 'PH';
    return 'IN';
  }

  CurrencyCountryOption get currentCountry => kCurrencyCountries.firstWhere(
    (c) => c.code == _selectedCountryCode,
    orElse: () => kCurrencyCountries.first,
  );

  List<CurrencyLanguageOption> get availableLanguages =>
      currentCountry.languages;

  CurrencyLanguageOption get selectedOption => kCurrencyLanguages.firstWhere(
    (l) => l.code == _selectedCode,
    orElse: () => kCurrencyLanguages.first,
  );

  static bool isValidCode(String code) =>
      kCurrencyLanguages.any((l) => l.code == code);

  void setCountry(String countryCode) {
    if (!kCurrencyCountries.any((c) => c.code == countryCode)) return;
    _selectedCountryCode = countryCode;
    // When a country is selected, always automatically select its preferred first language:
    _selectedCode = currentCountry.languages.first.code;
    onCountryPreferenceChanged?.call(_selectedCountryCode);
    onPreferenceChanged?.call(_selectedCode);
  }

  void setSelectedCode(String code) {
    if (!isValidCode(code)) return;
    _selectedCode = code;
    _selectedCountryCode = countryForLanguage(code);
    onPreferenceChanged?.call(_selectedCode);
  }

  /// Restore saved country and language preferences silently on startup
  /// without triggering asynchronous file-write callbacks.
  void restorePreferences({String? countryCode, String? languageCode}) {
    if (countryCode != null &&
        kCurrencyCountries.any((c) => c.code == countryCode)) {
      _selectedCountryCode = countryCode;
    }
    if (languageCode != null && isValidCode(languageCode)) {
      if (currentCountry.languages.any((l) => l.code == languageCode)) {
        _selectedCode = languageCode;
      } else {
        _selectedCode = currentCountry.languages.first.code;
      }
    } else {
      _selectedCode = currentCountry.languages.first.code;
    }
    _selectedCountryCode = countryForLanguage(_selectedCode);
  }

  void setPopupFace(PopupFace face) {
    _popupFace = face;
  }

  /// Flip between Language and Country faces.
  /// When flipping from country back to language, confirms the selected country
  /// and updates the active language to the country's default if needed.
  CurrencyLanguageOption confirmCountrySelection() {
    if (!currentCountry.languages.any((l) => l.code == _selectedCode)) {
      _selectedCode = currentCountry.languages.first.code;
    }
    onPreferenceChanged?.call(_selectedCode);
    onCountryPreferenceChanged?.call(_selectedCountryCode);
    return selectedOption;
  }

  PopupFace flipCard({bool isMuted = false}) {
    if (_popupFace == PopupFace.language) {
      return flipToCountry(isMuted: isMuted);
    } else {
      return flipToLanguage(isMuted: isMuted);
    }
  }

  /// Explicit swipe left: transitions from Language face to Country face.
  PopupFace swipeLeft({bool isMuted = false}) {
    if (_popupFace == PopupFace.language) {
      return flipToCountry(isMuted: isMuted);
    }
    return _popupFace;
  }

  /// Explicit swipe right: transitions from Country face back to Language face (confirming country).
  PopupFace swipeRight({bool isMuted = false}) {
    if (_popupFace == PopupFace.country) {
      return flipToLanguage(isMuted: isMuted);
    }
    return _popupFace;
  }

  /// Flip directly to Country Selection face.
  PopupFace flipToCountry({bool isMuted = false}) {
    _popupFace = PopupFace.country;
    final epoch = ++_announcementEpoch;
    if (!isMuted) {
      _announceCountry(epoch, currentCountry);
    }
    return _popupFace;
  }

  /// Flip directly to Language Selection face, confirming selected country.
  PopupFace flipToLanguage({bool isMuted = false}) {
    _popupFace = PopupFace.language;
    confirmCountrySelection();
    final epoch = ++_announcementEpoch;
    if (!isMuted) {
      _announceEpoch(epoch, selectedOption);
    }
    return _popupFace;
  }

  /// Short Volume Up: navigate within current face (with wraparound).
  CurrencyLanguageOption navigateUp({bool isMuted = false, int keyAgeMs = 0}) {
    if (_popupFace == PopupFace.country) {
      navigateCountryUp(isMuted: isMuted, keyAgeMs: keyAgeMs);
      return selectedOption;
    }
    return _stepLang(-1, isMuted: isMuted, keyAgeMs: keyAgeMs);
  }

  /// Short Volume Down: navigate within current face (with wraparound).
  CurrencyLanguageOption navigateDown({
    bool isMuted = false,
    int keyAgeMs = 0,
  }) {
    if (_popupFace == PopupFace.country) {
      navigateCountryDown(isMuted: isMuted, keyAgeMs: keyAgeMs);
      return selectedOption;
    }
    return _stepLang(1, isMuted: isMuted, keyAgeMs: keyAgeMs);
  }

  /// Navigate countries: UP (with wraparound)
  CurrencyCountryOption navigateCountryUp({
    bool isMuted = false,
    int keyAgeMs = 0,
  }) => _stepCountry(-1, isMuted: isMuted, keyAgeMs: keyAgeMs);

  /// Navigate countries: DOWN (with wraparound)
  CurrencyCountryOption navigateCountryDown({
    bool isMuted = false,
    int keyAgeMs = 0,
  }) => _stepCountry(1, isMuted: isMuted, keyAgeMs: keyAgeMs);

  CurrencyCountryOption _stepCountry(
    int delta, {
    bool isMuted = false,
    int keyAgeMs = 0,
  }) {
    final currentIdx = kCurrencyCountries.indexWhere(
      (c) => c.code == _selectedCountryCode,
    );
    final baseIdx = currentIdx < 0 ? 0 : currentIdx;
    final nextIdx =
        (baseIdx + delta + kCurrencyCountries.length) %
        kCurrencyCountries.length;
    final selectedCountry = kCurrencyCountries[nextIdx];

    _selectedCountryCode = selectedCountry.code;
    // Automatically select the first (preferred) language of the selected country:
    _selectedCode = selectedCountry.languages.first.code;
    onCountryPreferenceChanged?.call(selectedCountry.code);
    onPreferenceChanged?.call(_selectedCode);

    final epoch = ++_announcementEpoch;
    if (!isMuted) {
      _announceCountry(epoch, selectedCountry, keyAgeMs: keyAgeMs);
    }
    return selectedCountry;
  }

  Future<void> _announceCountry(
    int epoch,
    CurrencyCountryOption country, {
    int keyAgeMs = 0,
  }) async {
    final stop = onStopSpeech;
    if (stop != null) await stop();
    if (epoch != _announcementEpoch) return;

    final speak = onSpeak;
    if (speak != null) {
      unawaited(speak(country.spokenName, language: 'en-IN', interrupt: true));
    }
  }

  CurrencyLanguageOption _stepLang(
    int delta, {
    bool isMuted = false,
    int keyAgeMs = 0,
  }) {
    final langs = availableLanguages;
    final currentIdx = langs.indexWhere((l) => l.code == _selectedCode);
    final baseIdx = currentIdx < 0 ? 0 : currentIdx;
    final nextIdx = (baseIdx + delta + langs.length) % langs.length;
    final selected = langs[nextIdx];

    _selectedCode = selected.code;
    onPreferenceChanged?.call(selected.code);

    final epoch = ++_announcementEpoch;
    if (!isMuted) {
      final preempt = onPreemptSpeak;
      if (preempt != null) {
        unawaited(
          preempt(
            selected.spokenConfirm,
            language: selected.code,
            generationId: epoch,
            keyAgeMs: keyAgeMs,
          ),
        );
      } else {
        unawaited(_announceEpoch(epoch, selected));
      }
    } else {
      final stop = onStopSpeech;
      if (stop != null) {
        unawaited(stop());
      }
    }

    return selected;
  }

  Future<void> _announceEpoch(
    int epoch,
    CurrencyLanguageOption selected,
  ) async {
    final stop = onStopSpeech;
    if (stop != null) {
      await stop();
    }
    if (epoch != _announcementEpoch) return;

    final speak = onSpeak;
    if (speak != null) {
      await speak(
        selected.spokenConfirm,
        language: selected.code,
        interrupt: true,
      );
    }
  }
}

/// Pure state machine matching Android MainActivity's 2000 ms volume-key
/// long-press gesture rules for deterministic unit testing.
class VolumeGestureStateMachine {
  VolumeGestureStateMachine({
    this.longPressDuration = const Duration(milliseconds: 2000),
    this.onVolumeUpLongPress,
    this.onVolumeDownLongPress,
    this.onPopupVolumeUp,
    this.onPopupVolumeDown,
    this.onSystemVolumeUp,
    this.onSystemVolumeDown,
  });

  final Duration longPressDuration;
  final void Function()? onVolumeUpLongPress;
  final void Function()? onVolumeDownLongPress;
  final void Function()? onPopupVolumeUp;
  final void Function()? onPopupVolumeDown;
  final void Function()? onSystemVolumeUp;
  final void Function()? onSystemVolumeDown;

  bool isLanguagePopupOpen = false;

  bool _volUpPressed = false;
  bool _volUpLongTriggered = false;
  Timer? _volUpTimer;

  bool _volDownPressed = false;
  bool _volDownLongTriggered = false;
  Timer? _volDownTimer;

  void onVolumeUpDown({int repeatCount = 0}) {
    if (repeatCount > 0 || _volUpPressed) return;
    _volUpPressed = true;
    _volUpLongTriggered = false;
    if (isLanguagePopupOpen) {
      onPopupVolumeUp?.call();
    } else {
      _volUpTimer = Timer(longPressDuration, () {
        if (_volUpPressed && !_volUpLongTriggered && !isLanguagePopupOpen) {
          _volUpLongTriggered = true;
          onVolumeUpLongPress?.call();
        }
      });
    }
  }

  void onVolumeUpUp() {
    _volUpTimer?.cancel();
    _volUpTimer = null;
    final wasTriggered = _volUpLongTriggered;
    final wasPopup = isLanguagePopupOpen;
    _volUpPressed = false;
    _volUpLongTriggered = false;
    if (!wasTriggered && !wasPopup) {
      onSystemVolumeUp?.call();
    }
  }

  void onVolumeDownDown({int repeatCount = 0}) {
    if (repeatCount > 0 || _volDownPressed) return;
    _volDownPressed = true;
    _volDownLongTriggered = false;
    _volDownTimer = Timer(longPressDuration, () {
      if (_volDownPressed && !_volDownLongTriggered) {
        _volDownLongTriggered = true;
        onVolumeDownLongPress?.call();
      }
    });
  }

  void onVolumeDownUp() {
    _volDownTimer?.cancel();
    _volDownTimer = null;
    final wasTriggered = _volDownLongTriggered;
    final wasPopup = isLanguagePopupOpen;
    _volDownPressed = false;
    _volDownLongTriggered = false;
    if (!wasTriggered) {
      if (wasPopup) {
        onPopupVolumeDown?.call();
      } else {
        onSystemVolumeDown?.call();
      }
    }
  }

  void cancelAll() {
    _volUpTimer?.cancel();
    _volUpTimer = null;
    _volDownTimer?.cancel();
    _volDownTimer = null;
    _volUpPressed = false;
    _volUpLongTriggered = false;
    _volDownPressed = false;
    _volDownLongTriggered = false;
  }
}
