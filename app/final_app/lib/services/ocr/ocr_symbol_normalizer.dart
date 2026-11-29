/// Normalizes and expands currency, units, math symbols, phone numbers,
/// PIN/postal codes, and educational/technical acronyms into natural spoken
/// words for Text-To-Speech (TTS) across English (`en-IN`, `en-US`), Hindi (`hi-IN`),
/// Kannada (`kn-IN`), Tagalog (`fil-PH`), and Bisaya (`ceb-PH`).
class OcrSymbolNormalizer {
  static const Map<String, String> _knDigits = {
    '0': 'ಸೊನ್ನೆ',
    '1': 'ಒಂದು',
    '2': 'ಎರಡು',
    '3': 'ಮೂರು',
    '4': 'ನಾಲ್ಕು',
    '5': 'ಐದು',
    '6': 'ಆರು',
    '7': 'ಏಳು',
    '8': 'ಎಂಟು',
    '9': 'ಒಂಬತ್ತು',
  };

  static const Map<String, String> _hiDigits = {
    '0': 'शून्य',
    '1': 'एक',
    '2': 'दो',
    '3': 'तीन',
    '4': 'चार',
    '5': 'पाँच',
    '6': 'छह',
    '7': 'सात',
    '8': 'आठ',
    '9': 'नौ',
  };

  /// Checks whether a character rune represents a supported currency, math, or packaging symbol.
  static bool isSymbolRune(int rune) {
    return (rune >= 0x0021 && rune <= 0x002F) || // ! " # $ % & ' ( ) * + , - . /
        (rune >= 0x003A && rune <= 0x0040) || // : ; < = > ? @
        (rune >= 0x005B && rune <= 0x0060) || // [ \ ] ^ _ `
        (rune >= 0x007B && rune <= 0x007E) || // { | } ~
        (rune >= 0x00A0 && rune <= 0x00BF) || // Latin-1 symbols (£, ¥, §, ©, ®, °, ±, µ, etc.)
        rune == 0x00D7 || rune == 0x00F7 || // ×, ÷
        (rune >= 0x20A0 && rune <= 0x20CF) || // Currency symbols (₹, €, ₿, ₱, etc.)
        (rune >= 0x2100 && rune <= 0x214F) || // Letterlike symbols (№, ℃, ℉, ℞, Ω, etc.)
        (rune >= 0x2200 && rune <= 0x22FF) || // Math operators (±, ×, ÷, √, ∞, etc.)
        (rune >= 0x2700 && rune <= 0x27BF); // Dingbats / checkmarks (✓, ✔, ✗, ✘)
  }

  static String _digitsToSpoken(String digits, String language, {String separator = ' '}) {
    if (language == 'kn-IN') {
      return digits.split('').map((d) => _knDigits[d] ?? d).join(separator);
    } else if (language == 'hi-IN') {
      return digits.split('').map((d) => _hiDigits[d] ?? d).join(separator);
    } else {
      return digits.split('').join(separator);
    }
  }

  /// 1. Normalize Academic & Tech Branches & Acronyms.
  /// Prevents TTS engines from mispronouncing "AI-ML" as "AI millileter"
  /// across all supported languages.
  static String _normalizeBranchAndAcronyms(String text, String language) {
    String s = text;

    if (language == 'kn-IN') {
      // AI-ML variants -> ಎ ಐ ಎಂ ಎಲ್
      s = s.replaceAll(
        RegExp(r'\bAI[\s\-\/\&]+ML\b', caseSensitive: false),
        'ಎ ಐ ಎಂ ಎಲ್',
      );
      s = s.replaceAll(
        RegExp(r'\bAIML\b', caseSensitive: false),
        'ಎ ಐ ಎಂ ಎಲ್',
      );
      s = s.replaceAll(
        RegExp(r'\bCS[\s\-\/\&]+ML\b', caseSensitive: false),
        'ಸಿ ಎಸ್ ಎಂ ಎಲ್',
      );
      s = s.replaceAll(
        RegExp(r'\bCSE[\s\-\/\&]+ML\b', caseSensitive: false),
        'ಸಿ ಎಸ್ ಇ ಎಂ ಎಲ್',
      );
      s = s.replaceAll(
        RegExp(r'\bAI[\s\-\/\&]+DS\b', caseSensitive: false),
        'ಎ ಐ ಡಿ ಎಸ್',
      );

      // Standalone ML in tech/academic context (Department of ML, ML Branch, etc.)
      s = s.replaceAll(
        RegExp(
          r'(?<=\b(?:Dept(?:\s+of)?|Department(?:\s+of)?|Branch|Course|B\.?Tech|B\.?E\.?|M\.?Tech)\s+(?:in\s+)?)ML\b',
          caseSensitive: false,
        ),
        'ಎಂ ಎಲ್',
      );
      s = s.replaceAll(
        RegExp(
          r'\bML\s+(?:Branch|Department|Dept|Engineering|Course|Engineer|Algorithms?|Models?|Lab)\b',
          caseSensitive: false,
        ),
        'ಎಂ ಎಲ್ ',
      );
      s = s.replaceAll(
        RegExp(r'\b(?:and|&)\s+ML\b', caseSensitive: false),
        'ಮತ್ತು ಎಂ ಎಲ್',
      );

      // Standalone AI
      s = s.replaceAll(
        RegExp(
          r'\bAI\b(?!\s*[\d\.\:\-])',
          caseSensitive: true,
        ),
        'ಎ ಐ',
      );
    } else if (language == 'hi-IN') {
      // AI-ML variants -> एआई एमएल
      s = s.replaceAll(
        RegExp(r'\bAI[\s\-\/\&]+ML\b', caseSensitive: false),
        'एआई एमएल',
      );
      s = s.replaceAll(
        RegExp(r'\bAIML\b', caseSensitive: false),
        'एआई एमएल',
      );
      s = s.replaceAll(
        RegExp(r'\bCS[\s\-\/\&]+ML\b', caseSensitive: false),
        'सीएस एमएल',
      );
      s = s.replaceAll(
        RegExp(r'\bCSE[\s\-\/\&]+ML\b', caseSensitive: false),
        'सीएसई एमएल',
      );
      s = s.replaceAll(
        RegExp(r'\bAI[\s\-\/\&]+DS\b', caseSensitive: false),
        'एआई डीएस',
      );

      // Standalone ML in tech/academic context
      s = s.replaceAll(
        RegExp(
          r'(?<=\b(?:Dept(?:\s+of)?|Department(?:\s+of)?|Branch|Course|B\.?Tech|B\.?E\.?|M\.?Tech)\s+(?:in\s+)?)ML\b',
          caseSensitive: false,
        ),
        'एमएल',
      );
      s = s.replaceAll(
        RegExp(
          r'\bML\s+(?:Branch|Department|Dept|Engineering|Course|Engineer|Algorithms?|Models?|Lab)\b',
          caseSensitive: false,
        ),
        'एमएल ',
      );
      s = s.replaceAll(
        RegExp(r'\b(?:and|&)\s+ML\b', caseSensitive: false),
        'और एमएल',
      );

      // Standalone AI
      s = s.replaceAll(
        RegExp(
          r'\bAI\b(?!\s*[\d\.\:\-])',
          caseSensitive: true,
        ),
        'एआई',
      );
    } else {
      // English (en-IN, en-US), Tagalog (fil-PH), Bisaya (ceb-PH), and default
      // Spacing the letters "A I M L" ensures TTS never triggers the "ML" -> "milliliter" rule!
      s = s.replaceAll(
        RegExp(r'\bAI[\s\-\/\&]+ML\b', caseSensitive: false),
        'A I M L',
      );
      s = s.replaceAll(
        RegExp(r'\bAIML\b', caseSensitive: false),
        'A I M L',
      );
      s = s.replaceAll(
        RegExp(r'\bCS[\s\-\/\&]+ML\b', caseSensitive: false),
        'C S M L',
      );
      s = s.replaceAll(
        RegExp(r'\bCSE[\s\-\/\&]+ML\b', caseSensitive: false),
        'C S E M L',
      );
      s = s.replaceAll(
        RegExp(r'\bAI[\s\-\/\&]+DS\b', caseSensitive: false),
        'A I D S',
      );

      // Standalone ML in tech/academic context
      s = s.replaceAll(
        RegExp(
          r'(?<=\b(?:Dept(?:\s+of)?|Department(?:\s+of)?|Branch|Course|B\.?Tech|B\.?E\.?|M\.?Tech)\s+(?:in\s+)?)ML\b',
          caseSensitive: false,
        ),
        'M L',
      );
      s = s.replaceAll(
        RegExp(
          r'\bML\s+(?:Branch|Department|Dept|Engineering|Course|Engineer|Algorithms?|Models?|Lab)\b',
          caseSensitive: false,
        ),
        'M L ',
      );
      s = s.replaceAll(
        RegExp(r'\b(?:and|&)\s+ML\b', caseSensitive: false),
        'and M L',
      );

      // Standalone AI
      s = s.replaceAll(
        RegExp(
          r'\bAI\b(?!\s*[\d\.\:\-])',
          caseSensitive: true,
        ),
        'A I',
      );
    }

    return s;
  }

  /// 2. Normalize smart units of measurement.
  /// IMPORTANT: ONLY expands units when immediately preceded by a numeric quantity
  /// (integer or decimal). Standalone acronyms like ML are protected!
  static String _normalizeSmartUnits(String text, String language) {
    String s = text;

    if (language == 'kn-IN') {
      // Volume: ml only after a number
      s = s.replaceAllMapped(
        RegExp(r'(\d+(?:\.\d+)?)\s*(?:ml|mL|ML)\b'),
        (m) => '${m[1]} ಮಿಲಿಲೀಟರ್',
      );
      s = s.replaceAllMapped(
        RegExp(r'(\d+(?:\.\d+)?)\s*(?:l|L|ltr|ltrs|liter|liters|Litre|Litres)\b'),
        (m) => '${m[1]} ಲೀಟರ್',
      );

      // Weight / Mass
      s = s.replaceAllMapped(
        RegExp(r'(\d+(?:\.\d+)?)\s*(?:kg|kgs|KG|KGS)\b'),
        (m) => '${m[1]} ಕಿಲೋಗ್ರಾಂ',
      );
      s = s.replaceAllMapped(
        RegExp(r'(\d+(?:\.\d+)?)\s*(?:gm|gms|GM|GMS|g)\b'),
        (m) => '${m[1]} ಗ್ರಾಂ',
      );
      s = s.replaceAllMapped(
        RegExp(r'(\d+(?:\.\d+)?)\s*(?:mg|MG)\b'),
        (m) => '${m[1]} ಮಿಲಿಗ್ರಾಂ',
      );
      s = s.replaceAllMapped(
        RegExp(r'(\d+(?:\.\d+)?)\s*(?:mcg|MCG|µg)\b'),
        (m) => '${m[1]} ಮೈಕ್ರೋಗ್ರಾಂ',
      );

      // Speed
      s = s.replaceAllMapped(
        RegExp(r'(\d+(?:\.\d+)?)\s*(?:km\/h|kmph|KMPH)\b'),
        (m) => '${m[1]} ಕಿಲೋಮೀಟರ್ ಪ್ರತಿ ಗಂಟೆಗೆ',
      );
      s = s.replaceAllMapped(
        RegExp(r'(\d+(?:\.\d+)?)\s*(?:mph|MPH)\b'),
        (m) => '${m[1]} ಮೈಲಿ ಪ್ರತಿ ಗಂಟೆಗೆ',
      );

      // Length / Distance
      s = s.replaceAllMapped(
        RegExp(r'(\d+(?:\.\d+)?)\s*(?:km|kms|KM)\b(?!\s*\/)'),
        (m) => '${m[1]} ಕಿಲೋಮೀಟರ್',
      );
      s = s.replaceAllMapped(
        RegExp(r'(\d+(?:\.\d+)?)\s*(?:mtr|mtrs)\b'),
        (m) => '${m[1]} ಮೀಟರ್',
      );
      s = s.replaceAllMapped(
        RegExp(r'(\d+(?:\.\d+)?)\s*(?:cm|CM)\b'),
        (m) => '${m[1]} ಸೆಂಟಿಮೀಟರ್',
      );
      s = s.replaceAllMapped(
        RegExp(r'(\d+(?:\.\d+)?)\s*(?:mm|MM)\b'),
        (m) => '${m[1]} ಮಿಲಿಮೀಟರ್',
      );

      // Time
      s = s.replaceAllMapped(
        RegExp(r'(\d+)\s*(?:min|mins)\b'),
        (m) => '${m[1]} ನಿಮಿಷ',
      );
      s = s.replaceAllMapped(
        RegExp(r'(\d+)\s*(?:hr|hrs)\b'),
        (m) => '${m[1]} ಗಂಟೆ',
      );
      s = s.replaceAllMapped(
        RegExp(r'(\d+)\s*(?:sec|secs)\b'),
        (m) => '${m[1]} ಸೆಕೆಂಡು',
      );

      // Electrical & Memory
      s = s.replaceAllMapped(
        RegExp(r'(\d+)\s*(?:V|volts|Volts)\b'),
        (m) => '${m[1]} ವೋಲ್ಟ್',
      );
      s = s.replaceAllMapped(
        RegExp(r'(\d+)\s*(?:amps|Amps|ಆಂಪಿಯರ್)\b|(\d+)\s+A\b'),
        (m) => '${m[1] ?? m[2]} ಆಂಪಿಯರ್',
      );
      s = s.replaceAllMapped(
        RegExp(r'(\d+)\s*(?:Hz|hz)\b'),
        (m) => '${m[1]} ಹರ್ಟ್ಜ್',
      );
      s = s.replaceAllMapped(
        RegExp(r'(\d+)\s*(?:W|watts|Watts)\b'),
        (m) => '${m[1]} ವ್ಯಾಟ್ಸ್',
      );
      s = s.replaceAllMapped(
        RegExp(r'(\d+)\s*(?:GB|gb)\b'),
        (m) => '${m[1]} ಗಿಗಾಬೈಟ್',
      );
      s = s.replaceAllMapped(
        RegExp(r'(\d+)\s*(?:MB|mb)\b'),
        (m) => '${m[1]} ಮೆಗಾಬೈಟ್',
      );
      s = s.replaceAllMapped(
        RegExp(r'(\d+)\s*(?:KB|kb)\b'),
        (m) => '${m[1]} ಕಿಲೋಬೈಟ್',
      );
      s = s.replaceAllMapped(
        RegExp(r'(\d+)\s*(?:TB|tb)\b'),
        (m) => '${m[1]} ಟೆರಾಬೈಟ್',
      );
    } else if (language == 'hi-IN') {
      // Volume: ml only after a number
      s = s.replaceAllMapped(
        RegExp(r'(\d+(?:\.\d+)?)\s*(?:ml|mL|ML)\b'),
        (m) => '${m[1]} मिलीलीटर',
      );
      s = s.replaceAllMapped(
        RegExp(r'(\d+(?:\.\d+)?)\s*(?:l|L|ltr|ltrs|liter|liters|Litre|Litres)\b'),
        (m) => '${m[1]} लीटर',
      );

      // Weight / Mass
      s = s.replaceAllMapped(
        RegExp(r'(\d+(?:\.\d+)?)\s*(?:kg|kgs|KG|KGS)\b'),
        (m) => '${m[1]} किलोग्राम',
      );
      s = s.replaceAllMapped(
        RegExp(r'(\d+(?:\.\d+)?)\s*(?:gm|gms|GM|GMS|g)\b'),
        (m) => '${m[1]} ग्राम',
      );
      s = s.replaceAllMapped(
        RegExp(r'(\d+(?:\.\d+)?)\s*(?:mg|MG)\b'),
        (m) => '${m[1]} मिलीग्राम',
      );
      s = s.replaceAllMapped(
        RegExp(r'(\d+(?:\.\d+)?)\s*(?:mcg|MCG|µg)\b'),
        (m) => '${m[1]} माइक्रोग्राम',
      );

      // Speed
      s = s.replaceAllMapped(
        RegExp(r'(\d+(?:\.\d+)?)\s*(?:km\/h|kmph|KMPH)\b'),
        (m) => '${m[1]} किलोमीटर प्रति घंटा',
      );
      s = s.replaceAllMapped(
        RegExp(r'(\d+(?:\.\d+)?)\s*(?:mph|MPH)\b'),
        (m) => '${m[1]} मील प्रति घंटा',
      );

      // Length / Distance
      s = s.replaceAllMapped(
        RegExp(r'(\d+(?:\.\d+)?)\s*(?:km|kms|KM)\b(?!\s*\/)'),
        (m) => '${m[1]} किलोमीटर',
      );
      s = s.replaceAllMapped(
        RegExp(r'(\d+(?:\.\d+)?)\s*(?:mtr|mtrs)\b'),
        (m) => '${m[1]} मीटर',
      );
      s = s.replaceAllMapped(
        RegExp(r'(\d+(?:\.\d+)?)\s*(?:cm|CM)\b'),
        (m) => '${m[1]} सेंटीमीटर',
      );
      s = s.replaceAllMapped(
        RegExp(r'(\d+(?:\.\d+)?)\s*(?:mm|MM)\b'),
        (m) => '${m[1]} मिलीमीटर',
      );

      // Time
      s = s.replaceAllMapped(
        RegExp(r'(\d+)\s*(?:min|mins)\b'),
        (m) => '${m[1]} मिनट',
      );
      s = s.replaceAllMapped(
        RegExp(r'(\d+)\s*(?:hr|hrs)\b'),
        (m) => '${m[1]} घंटे',
      );
      s = s.replaceAllMapped(
        RegExp(r'(\d+)\s*(?:sec|secs)\b'),
        (m) => '${m[1]} सेकंड',
      );

      // Electrical & Memory
      s = s.replaceAllMapped(
        RegExp(r'(\d+)\s*(?:V|volts|Volts)\b'),
        (m) => '${m[1]} वोल्ट',
      );
      s = s.replaceAllMapped(
        RegExp(r'(\d+)\s*(?:amps|Amps|एम्पीयर)\b|(\d+)\s+A\b'),
        (m) => '${m[1] ?? m[2]} एम्पीयर',
      );
      s = s.replaceAllMapped(
        RegExp(r'(\d+)\s*(?:Hz|hz)\b'),
        (m) => '${m[1]} हर्ट्ज़',
      );
      s = s.replaceAllMapped(
        RegExp(r'(\d+)\s*(?:W|watts|Watts)\b'),
        (m) => '${m[1]} वाट',
      );
      s = s.replaceAllMapped(
        RegExp(r'(\d+)\s*(?:GB|gb)\b'),
        (m) => '${m[1]} गीगाबाइट',
      );
      s = s.replaceAllMapped(
        RegExp(r'(\d+)\s*(?:MB|mb)\b'),
        (m) => '${m[1]} मेगाबाइट',
      );
      s = s.replaceAllMapped(
        RegExp(r'(\d+)\s*(?:KB|kb)\b'),
        (m) => '${m[1]} किलोबाइट',
      );
      s = s.replaceAllMapped(
        RegExp(r'(\d+)\s*(?:TB|tb)\b'),
        (m) => '${m[1]} टेराबाइट',
      );
    } else {
      // English, Tagalog, Bisaya, and default
      // Volume: ml only after a number
      s = s.replaceAllMapped(
        RegExp(r'(\d+(?:\.\d+)?)\s*(?:ml|mL|ML)\b'),
        (m) => '${m[1]} milliliters',
      );
      s = s.replaceAllMapped(
        RegExp(r'(\d+(?:\.\d+)?)\s*(?:l|L|ltr|ltrs|liter|liters|Litre|Litres)\b'),
        (m) => '${m[1]} liters',
      );

      // Weight / Mass
      s = s.replaceAllMapped(
        RegExp(r'(\d+(?:\.\d+)?)\s*(?:kg|kgs|KG|KGS)\b'),
        (m) => '${m[1]} kilograms',
      );
      s = s.replaceAllMapped(
        RegExp(r'(\d+(?:\.\d+)?)\s*(?:gm|gms|GM|GMS)\b'),
        (m) => '${m[1]} grams',
      );
      s = s.replaceAllMapped(
        RegExp(r'(\d+(?:\.\d+)?)\s*(?:mg|MG)\b'),
        (m) => '${m[1]} milligrams',
      );
      s = s.replaceAllMapped(
        RegExp(r'(\d+(?:\.\d+)?)\s*(?:mcg|MCG|µg)\b'),
        (m) => '${m[1]} micrograms',
      );

      // Speed
      s = s.replaceAllMapped(
        RegExp(r'(\d+(?:\.\d+)?)\s*(?:km\/h|kmph|KMPH)\b'),
        (m) {
          if (language == 'fil-PH' || language == 'tl-PH') {
            return '${m[1]} kilometro bawat oras';
          } else if (language == 'ceb-PH') {
            return '${m[1]} kilometro matag oras';
          }
          return '${m[1]} kilometers per hour';
        },
      );
      s = s.replaceAllMapped(
        RegExp(r'(\d+(?:\.\d+)?)\s*(?:mph|MPH)\b'),
        (m) => '${m[1]} miles per hour',
      );

      // Length / Distance
      s = s.replaceAllMapped(
        RegExp(r'(\d+(?:\.\d+)?)\s*(?:km|kms|KM)\b(?!\s*\/)'),
        (m) => (language == 'fil-PH' || language == 'tl-PH' || language == 'ceb-PH')
            ? '${m[1]} kilometro'
            : '${m[1]} kilometers',
      );
      s = s.replaceAllMapped(
        RegExp(r'(\d+(?:\.\d+)?)\s*(?:mtr|mtrs)\b'),
        (m) => (language == 'fil-PH' || language == 'tl-PH' || language == 'ceb-PH')
            ? '${m[1]} metro'
            : '${m[1]} meters',
      );
      s = s.replaceAllMapped(
        RegExp(r'(\d+(?:\.\d+)?)\s*(?:cm|CM)\b'),
        (m) => (language == 'fil-PH' || language == 'tl-PH' || language == 'ceb-PH')
            ? '${m[1]} sentimetro'
            : '${m[1]} centimeters',
      );
      s = s.replaceAllMapped(
        RegExp(r'(\d+(?:\.\d+)?)\s*(?:mm|MM)\b'),
        (m) => (language == 'fil-PH' || language == 'tl-PH' || language == 'ceb-PH')
            ? '${m[1]} milimetro'
            : '${m[1]} millimeters',
      );

      // Time
      s = s.replaceAllMapped(
        RegExp(r'(\d+)\s*(?:min|mins)\b'),
        (m) => (language == 'fil-PH' || language == 'tl-PH')
            ? '${m[1]} minuto'
            : (language == 'ceb-PH' ? '${m[1]} minutos' : '${m[1]} minutes'),
      );
      s = s.replaceAllMapped(
        RegExp(r'(\d+)\s*(?:hr|hrs)\b'),
        (m) => (language == 'fil-PH' || language == 'tl-PH' || language == 'ceb-PH')
            ? '${m[1]} oras'
            : '${m[1]} hours',
      );
      s = s.replaceAllMapped(
        RegExp(r'(\d+)\s*(?:sec|secs)\b'),
        (m) => (language == 'fil-PH' || language == 'tl-PH' || language == 'ceb-PH')
            ? '${m[1]} segundo'
            : '${m[1]} seconds',
      );

      // Electrical & Memory
      s = s.replaceAllMapped(
        RegExp(r'(\d+)\s*(?:V|volts|Volts)\b'),
        (m) => '${m[1]} volts',
      );
      s = s.replaceAllMapped(
        RegExp(r'(\d+)\s*(?:amps|Amps)\b|(\d+)\s+A\b'),
        (m) => '${m[1] ?? m[2]} amps',
      );
      s = s.replaceAllMapped(
        RegExp(r'(\d+)\s*(?:Hz|hz)\b'),
        (m) => '${m[1]} hertz',
      );
      s = s.replaceAllMapped(
        RegExp(r'(\d+)\s*(?:W|watts|Watts)\b'),
        (m) => '${m[1]} watts',
      );
      s = s.replaceAllMapped(
        RegExp(r'(\d+)\s*(?:GB|gb)\b'),
        (m) => '${m[1]} gigabytes',
      );
      s = s.replaceAllMapped(
        RegExp(r'(\d+)\s*(?:MB|mb)\b'),
        (m) => '${m[1]} megabytes',
      );
      s = s.replaceAllMapped(
        RegExp(r'(\d+)\s*(?:KB|kb)\b'),
        (m) => '${m[1]} kilobytes',
      );
      s = s.replaceAllMapped(
        RegExp(r'(\d+)\s*(?:TB|tb)\b'),
        (m) => '${m[1]} terabytes',
      );
    }

    return s;
  }

  /// 3. Normalize Contact & Phone numbers.
  /// Formats long numbers into grouped, spaced digits so TTS engines
  /// never read contact numbers in billions/millions/crores!
  static String _normalizeContactAndPhoneNumbers(String text, String language) {
    String s = text;

    // Contact label standardization
    String contactLabel;
    String mobileLabel;
    String phoneLabel;
    String callLabel;
    String helplineLabel;

    if (language == 'kn-IN') {
      contactLabel = 'ಸಂಪರ್ಕ ಸಂಖ್ಯೆ: ';
      mobileLabel = 'ಮೊಬೈಲ್ ಸಂಖ್ಯೆ: ';
      phoneLabel = 'ದೂರವಾಣಿ ಸಂಖ್ಯೆ: ';
      callLabel = 'ಕರೆ: ';
      helplineLabel = 'ಸಹಾಯವಾಣಿ ಸಂಖ್ಯೆ: ';
    } else if (language == 'hi-IN') {
      contactLabel = 'संपर्क नंबर: ';
      mobileLabel = 'मोबाइल नंबर: ';
      phoneLabel = 'फ़ोन नंबर: ';
      callLabel = 'कॉल: ';
      helplineLabel = 'हेल्पलाइन नंबर: ';
    } else if (language == 'fil-PH' || language == 'tl-PH') {
      contactLabel = 'Numero ng contact: ';
      mobileLabel = 'Numero ng mobile: ';
      phoneLabel = 'Numero ng telepono: ';
      callLabel = 'Tawag: ';
      helplineLabel = 'Numero ng helpline: ';
    } else if (language == 'ceb-PH') {
      contactLabel = 'Numero sa contact: ';
      mobileLabel = 'Numero sa mobile: ';
      phoneLabel = 'Numero sa telepono: ';
      callLabel = 'Tawag: ';
      helplineLabel = 'Numero sa helpline: ';
    } else {
      contactLabel = 'Contact: ';
      mobileLabel = 'Mobile: ';
      phoneLabel = 'Phone: ';
      callLabel = 'Call: ';
      helplineLabel = 'Helpline: ';
    }

    // A. Explicit phone prefix labels with numbers
    // 1. Mobile
    s = s.replaceAllMapped(
      RegExp(r'\b(?:Mob(?:ile)?|Cell)\s*(?:No\.?|Number)?\s*[:\-]?\s*(\+?\d[\d\s\-\(\)\.]{6,15}\d)\b', caseSensitive: false),
      (m) {
        final digits = m[1]!.replaceAll(RegExp(r'\D'), '');
        final formatted = _formatPhoneNumberDigits(digits, language, originalRaw: m[1]!);
        return '$mobileLabel$formatted';
      },
    );

    // 2. Phone / Telephone
    s = s.replaceAllMapped(
      RegExp(r'\b(?:Ph(?:one)?|Tel(?:ephone)?)\s*(?:No\.?|Number)?\s*[:\-]?\s*(\+?\d[\d\s\-\(\)\.]{6,15}\d)\b', caseSensitive: false),
      (m) {
        final digits = m[1]!.replaceAll(RegExp(r'\D'), '');
        final formatted = _formatPhoneNumberDigits(digits, language, originalRaw: m[1]!);
        return '$phoneLabel$formatted';
      },
    );

    // 3. Call
    s = s.replaceAllMapped(
      RegExp(r'\b(?:Call)\s*[:\-]?\s*(\+?\d[\d\s\-\(\)\.]{6,15}\d)\b', caseSensitive: false),
      (m) {
        final digits = m[1]!.replaceAll(RegExp(r'\D'), '');
        final formatted = _formatPhoneNumberDigits(digits, language, originalRaw: m[1]!);
        return '$callLabel$formatted';
      },
    );

    // 4. Contact / Helpline / Toll Free
    s = s.replaceAllMapped(
      RegExp(r'\b(?:Contact|Customer\s*Care|Helpline|Toll\s*Free)\s*(?:No\.?|Number)?\s*[:\-]?\s*(\+?\d[\d\s\-\(\)\.]{6,15}\d)\b', caseSensitive: false),
      (m) {
        final digits = m[1]!.replaceAll(RegExp(r'\D'), '');
        final formatted = _formatPhoneNumberDigits(digits, language, originalRaw: m[1]!);
        return '$contactLabel$formatted';
      },
    );

    // B. Standalone phone numbers with country codes or standard structures
    // 1. +91 Indian format (+91 XXXXX XXXXX or +91XXXXXXXXXX)
    s = s.replaceAllMapped(
      RegExp(r'\+91[\s\-]?([6-9]\d{4})[\s\-]?(\d{5})\b'),
      (m) {
        final d1 = m[1]!;
        final d2 = m[2]!;
        if (language == 'kn-IN') {
          return 'ಪ್ಲಸ್ ಒಂಬತ್ತು ಒಂದು, ${_digitsToSpoken(d1, language)}, ${_digitsToSpoken(d2, language)}';
        } else if (language == 'hi-IN') {
          return 'प्लस नौ एक, ${_digitsToSpoken(d1, language)}, ${_digitsToSpoken(d2, language)}';
        } else {
          return 'plus 9 1, ${d1.split('').join(' ')}, ${d2.split('').join(' ')}';
        }
      },
    );

    // 2. +1 US format (+1 (XXX) XXX-XXXX or +1-XXX-XXX-XXXX)
    s = s.replaceAllMapped(
      RegExp(r'\+1[\s\-]?(?:\((\d{3})\)|(\d{3}))[\s\-]?(\d{3})[\s\-]?(\d{4})\b'),
      (m) {
        final d1 = m[1] ?? m[2]!;
        final d2 = m[3]!;
        final d3 = m[4]!;
        if (language == 'kn-IN') {
          return 'ಪ್ಲಸ್ ಒಂದು, ${_digitsToSpoken(d1, language)}, ${_digitsToSpoken(d2, language)}, ${_digitsToSpoken(d3, language)}';
        } else if (language == 'hi-IN') {
          return 'प्लस एक, ${_digitsToSpoken(d1, language)}, ${_digitsToSpoken(d2, language)}, ${_digitsToSpoken(d3, language)}';
        } else {
          return 'plus 1, ${d1.split('').join(' ')}, ${d2.split('').join(' ')}, ${d3.split('').join(' ')}';
        }
      },
    );

    // 3. +63 Philippines format (+63 9XX XXX XXXX)
    s = s.replaceAllMapped(
      RegExp(r'\+63[\s\-]?(\d{3})[\s\-]?(\d{3})[\s\-]?(\d{4})\b'),
      (m) {
        final d1 = m[1]!;
        final d2 = m[2]!;
        final d3 = m[3]!;
        return 'plus 6 3, ${d1.split('').join(' ')}, ${d2.split('').join(' ')}, ${d3.split('').join(' ')}';
      },
    );

    // 4. Philippines domestic mobile (09XX XXX XXXX)
    s = s.replaceAllMapped(
      RegExp(r'\b(09\d{2})[\s\-]?(\d{3})[\s\-]?(\d{4})\b'),
      (m) {
        final d1 = m[1]!;
        final d2 = m[2]!;
        final d3 = m[3]!;
        return '${d1.split('').join(' ')}, ${d2.split('').join(' ')}, ${d3.split('').join(' ')}';
      },
    );

    // 5. Standard Toll-Free (1800 XXX XXXX or 1-800-XXX-XXXX)
    s = s.replaceAllMapped(
      RegExp(r'\b(?:1[\s\-])?1?800[\s\-](\d{3,4})[\s\-](\d{3,4})\b'),
      (m) {
        final d1 = m[1]!;
        final d2 = m[2]!;
        if (language == 'kn-IN') {
          return 'ಒಂದು ಎಂಟು ಸೊನ್ನೆ ಸೊನ್ನೆ, ${_digitsToSpoken(d1, language)}, ${_digitsToSpoken(d2, language)}';
        } else if (language == 'hi-IN') {
          return 'एक आठ शून्य शून्य, ${_digitsToSpoken(d1, language)}, ${_digitsToSpoken(d2, language)}';
        } else {
          return '1 8 0 0, ${d1.split('').join(' ')}, ${d2.split('').join(' ')}';
        }
      },
    );

    // 6. Standard US 10-digit phone (XXX) XXX-XXXX or XXX-XXX-XXXX
    s = s.replaceAllMapped(
      RegExp(r'\b(?:\((\d{3})\)|(\d{3}))[\s\-\.](\d{3})[\s\-\.](\d{4})\b'),
      (m) {
        final d1 = m[1] ?? m[2]!;
        final d2 = m[3]!;
        final d3 = m[4]!;
        return '${d1.split('').join(' ')}, ${d2.split('').join(' ')}, ${d3.split('').join(' ')}';
      },
    );

    // 7. Indian 10-digit mobile starting with 6, 7, 8, or 9 (standalone without currency symbols)
    s = s.replaceAllMapped(
      RegExp(r'(?<![₹\$€£¥₱\d\.\-])\b([6-9]\d{4})[\s\-]?(\d{5})\b(?![₹\$€£¥₱\d\.\-])'),
      (m) {
        final d1 = m[1]!;
        final d2 = m[2]!;
        if (language == 'kn-IN') {
          return '$contactLabel${_digitsToSpoken(d1, language)}, ${_digitsToSpoken(d2, language)}';
        } else if (language == 'hi-IN') {
          return '$contactLabel${_digitsToSpoken(d1, language)}, ${_digitsToSpoken(d2, language)}';
        } else {
          return '$contactLabel${d1.split('').join(' ')}, ${d2.split('').join(' ')}';
        }
      },
    );

    // 8. Landline with STD code: 0XX-XXXXXXX or 0XXX-XXXXXXX
    s = s.replaceAllMapped(
      RegExp(r'\b(0\d{2,4})[\s\-](\d{6,8})\b'),
      (m) {
        final std = m[1]!;
        final num = m[2]!;
        final mid = num.length ~/ 2;
        final n1 = num.substring(0, mid);
        final n2 = num.substring(mid);
        if (language == 'kn-IN') {
          return '${_digitsToSpoken(std, language)}, ${_digitsToSpoken(n1, language)}, ${_digitsToSpoken(n2, language)}';
        } else if (language == 'hi-IN') {
          return '${_digitsToSpoken(std, language)}, ${_digitsToSpoken(n1, language)}, ${_digitsToSpoken(n2, language)}';
        } else {
          return '${std.split('').join(' ')}, ${n1.split('').join(' ')}, ${n2.split('').join(' ')}';
        }
      },
    );

    return s;
  }

  static String _formatPhoneNumberDigits(String digits, String language, {required String originalRaw}) {
    if (digits.length == 10) {
      final d1 = digits.substring(0, 5);
      final d2 = digits.substring(5);
      if (language == 'kn-IN') {
        return '${_digitsToSpoken(d1, language)}, ${_digitsToSpoken(d2, language)}';
      } else if (language == 'hi-IN') {
        return '${_digitsToSpoken(d1, language)}, ${_digitsToSpoken(d2, language)}';
      } else {
        return '${d1.split('').join(' ')}, ${d2.split('').join(' ')}';
      }
    } else if (digits.length == 12 && digits.startsWith('91')) {
      final d1 = digits.substring(2, 7);
      final d2 = digits.substring(7);
      if (language == 'kn-IN') {
        return 'ಪ್ಲಸ್ ಒಂಬತ್ತು ಒಂದು, ${_digitsToSpoken(d1, language)}, ${_digitsToSpoken(d2, language)}';
      } else if (language == 'hi-IN') {
        return 'प्लस नौ एक, ${_digitsToSpoken(d1, language)}, ${_digitsToSpoken(d2, language)}';
      } else {
        return 'plus 9 1, ${d1.split('').join(' ')}, ${d2.split('').join(' ')}';
      }
    } else if (digits.length == 11 && digits.startsWith('1')) {
      final d1 = digits.substring(1, 4);
      final d2 = digits.substring(4, 7);
      final d3 = digits.substring(7);
      return 'plus 1, ${d1.split('').join(' ')}, ${d2.split('').join(' ')}, ${d3.split('').join(' ')}';
    } else {
      // Split digits into groups of 3 or 4 with pauses
      final chunks = <String>[];
      for (int i = 0; i < digits.length; i += 3) {
        final end = (i + 3 < digits.length) ? i + 3 : digits.length;
        chunks.add(_digitsToSpoken(digits.substring(i, end), language));
      }
      return chunks.join(', ');
    }
  }

  /// 4. Normalize PIN codes, ZIP codes, and Postal codes.
  /// Formats PIN/postal codes into digit-by-digit spoken words
  /// so TTS never reads "560001" as "five hundred sixty thousand one"!
  static String _normalizePinAndPostalCodes(String text, String language) {
    String s = text;

    String pinLabel;
    String zipLabel;
    String postalLabel;

    if (language == 'kn-IN') {
      pinLabel = 'ಪಿನ್ ಕೋಡ್: ';
      zipLabel = 'ಜಿಪ್ ಕೋಡ್: ';
      postalLabel = 'ಅಂಚೆ ಕೋಡ್: ';
    } else if (language == 'hi-IN') {
      pinLabel = 'पिन कोड: ';
      zipLabel = 'ज़िप कोड: ';
      postalLabel = 'डाक कोड: ';
    } else {
      pinLabel = 'PIN code: ';
      zipLabel = 'ZIP code: ';
      postalLabel = 'Postal code: ';
    }

    // A. Explicit PIN code labels: "PIN: 560001", "PIN code 560001", "Pincode: 560 001", "PIN - 560001"
    s = s.replaceAllMapped(
      RegExp(r'\bPIN(?:\s*code)?\s*[:\-]?\s*([1-9]\d{2})[\s\-]?(\d{3})\b', caseSensitive: false),
      (m) {
        final p1 = m[1]!;
        final p2 = m[2]!;
        if (language == 'kn-IN') {
          return '$pinLabel${_digitsToSpoken(p1, language)}, ${_digitsToSpoken(p2, language)}';
        } else if (language == 'hi-IN') {
          return '$pinLabel${_digitsToSpoken(p1, language)}, ${_digitsToSpoken(p2, language)}';
        } else {
          return '$pinLabel${p1.split('').join(' ')}, ${p2.split('').join(' ')}';
        }
      },
    );

    s = s.replaceAllMapped(
      RegExp(r'\bPincode\s*[:\-]?\s*([1-9]\d{2})[\s\-]?(\d{3})\b', caseSensitive: false),
      (m) {
        final p1 = m[1]!;
        final p2 = m[2]!;
        if (language == 'kn-IN') {
          return '$pinLabel${_digitsToSpoken(p1, language)}, ${_digitsToSpoken(p2, language)}';
        } else if (language == 'hi-IN') {
          return '$pinLabel${_digitsToSpoken(p1, language)}, ${_digitsToSpoken(p2, language)}';
        } else {
          return '$pinLabel${p1.split('').join(' ')}, ${p2.split('').join(' ')}';
        }
      },
    );

    // B. Explicit ZIP code labels: "ZIP: 90210", "Zip code 90210", "ZIP 90210-1234", "ZIP 1000", "ZIP: 6000"
    s = s.replaceAllMapped(
      RegExp(r'\bZip(?:\s*code)?\s*[:\-]?\s*(\d{4,5})(?:[\-](\d{4}))?\b', caseSensitive: false),
      (m) {
        final z1 = m[1]!;
        final z2 = m[2];
        final base = z1.split('').join(' ');
        if (z2 != null) {
          return '$zipLabel$base, ${z2.split('').join(' ')}';
        }
        return '$zipLabel$base';
      },
    );

    // C. Explicit Postal Code: "Postal code: 1000"
    s = s.replaceAllMapped(
      RegExp(r'\bPostal(?:\s*code)?\s*[:\-]?\s*(\d{4,6})\b', caseSensitive: false),
      (m) {
        final code = m[1]!;
        return '$postalLabel${code.split('').join(' ')}';
      },
    );

    // D. Address context: City or State followed by 6-digit PIN code (e.g. "Bengaluru - 560001", "Karnataka 560001", "Mumbai 400001")
    s = s.replaceAllMapped(
      RegExp(r'\b([A-Za-z]{3,20}[\s,]+(?:[\-]\s*)?)([1-9]\d{2})[\s\-]?(\d{3})\b'),
      (m) {
        final prefix = m[1]!;
        final p1 = m[2]!;
        final p2 = m[3]!;
        if (language == 'kn-IN') {
          return '$prefix$pinLabel${_digitsToSpoken(p1, language)}, ${_digitsToSpoken(p2, language)}';
        } else if (language == 'hi-IN') {
          return '$prefix$pinLabel${_digitsToSpoken(p1, language)}, ${_digitsToSpoken(p2, language)}';
        } else {
          return '$prefix$pinLabel${p1.split('').join(' ')}, ${p2.split('').join(' ')}';
        }
      },
    );

    // E. Standalone 6-digit Indian PIN code starting with 1-9 (e.g. "560001" or "560 001")
    // Note: guarded against currency signs, decimals, or already expanded words
    s = s.replaceAllMapped(
      RegExp(r'(?<![₹\$€£¥₱\d\.\-\+])\b([1-9]\d{2})[\s\-]?(\d{3})\b(?![₹\$€£¥₱\d\.\-])'),
      (m) {
        final p1 = m[1]!;
        final p2 = m[2]!;
        if (language == 'kn-IN') {
          return '$pinLabel${_digitsToSpoken(p1, language)}, ${_digitsToSpoken(p2, language)}';
        } else if (language == 'hi-IN') {
          return '$pinLabel${_digitsToSpoken(p1, language)}, ${_digitsToSpoken(p2, language)}';
        } else {
          return '$pinLabel${p1.split('').join(' ')}, ${p2.split('').join(' ')}';
        }
      },
    );

    return s;
  }

  /// 5. Normalize long digit sequences (Aadhaar 12-digit, Card 16-digit, 7+ digits).
  /// Ensures TTS never says "nine billion..." on long sequences.
  static String _normalizeLongDigitSequences(String text, String language) {
    String s = text;

    // 12-digit numbers (Aadhaar or Bank Account: XXXX XXXX XXXX or XXXXXXXXXXXX)
    s = s.replaceAllMapped(
      RegExp(r'(?<![₹\$€£¥₱\d\.\-\+])\b(\d{4})[\s\-]?(\d{4})[\s\-]?(\d{4})\b(?![₹\$€£¥₱\d\.\-])'),
      (m) {
        final g1 = m[1]!;
        final g2 = m[2]!;
        final g3 = m[3]!;
        if (language == 'kn-IN') {
          return '${_digitsToSpoken(g1, language)}, ${_digitsToSpoken(g2, language)}, ${_digitsToSpoken(g3, language)}';
        } else if (language == 'hi-IN') {
          return '${_digitsToSpoken(g1, language)}, ${_digitsToSpoken(g2, language)}, ${_digitsToSpoken(g3, language)}';
        } else {
          return '${g1.split('').join(' ')}, ${g2.split('').join(' ')}, ${g3.split('').join(' ')}';
        }
      },
    );

    // 16-digit numbers (Card / Reference: XXXX XXXX XXXX XXXX or 16 contiguous digits)
    s = s.replaceAllMapped(
      RegExp(r'(?<![₹\$€£¥₱\d\.\-\+])\b(\d{4})[\s\-]?(\d{4})[\s\-]?(\d{4})[\s\-]?(\d{4})\b(?![₹\$€£¥₱\d\.\-])'),
      (m) {
        final g1 = m[1]!;
        final g2 = m[2]!;
        final g3 = m[3]!;
        final g4 = m[4]!;
        if (language == 'kn-IN') {
          return '${_digitsToSpoken(g1, language)}, ${_digitsToSpoken(g2, language)}, ${_digitsToSpoken(g3, language)}, ${_digitsToSpoken(g4, language)}';
        } else if (language == 'hi-IN') {
          return '${_digitsToSpoken(g1, language)}, ${_digitsToSpoken(g2, language)}, ${_digitsToSpoken(g3, language)}, ${_digitsToSpoken(g4, language)}';
        } else {
          return '${g1.split('').join(' ')}, ${g2.split('').join(' ')}, ${g3.split('').join(' ')}, ${g4.split('').join(' ')}';
        }
      },
    );

    // Any remaining 7 to 11 contiguous digits
    s = s.replaceAllMapped(
      RegExp(r'(?<![₹\$€£¥₱\d\.\-\+])\b(\d{7,11})\b(?![₹\$€£¥₱\d\.\-])'),
      (m) {
        final raw = m[1]!;
        final mid = raw.length ~/ 2;
        final c1 = raw.substring(0, mid);
        final c2 = raw.substring(mid);
        if (language == 'kn-IN') {
          return '${_digitsToSpoken(c1, language)}, ${_digitsToSpoken(c2, language)}';
        } else if (language == 'hi-IN') {
          return '${_digitsToSpoken(c1, language)}, ${_digitsToSpoken(c2, language)}';
        } else {
          return '${c1.split('').join(' ')}, ${c2.split('').join(' ')}';
        }
      },
    );

    return s;
  }

  /// 6. Normalize currency, math, and everyday symbols.
  static String _normalizeSymbolsAndCurrency(String text, String language) {
    String s = text;

    if (language == 'kn-IN') {
      // 1. Currency with amount
      s = s.replaceAllMapped(RegExp(r'(?:₹|Rs\.?|INR)\s*(\d+(?:\.\d+)?)', caseSensitive: false), (m) => '${m[1]} ರೂಪಾಯಿ');
      s = s.replaceAllMapped(RegExp(r'\$\s*(\d+(?:\.\d+)?)'), (m) => '${m[1]} ಡಾಲರ್');
      s = s.replaceAllMapped(RegExp(r'€\s*(\d+(?:\.\d+)?)'), (m) => '${m[1]} ಯೂರೋ');
      s = s.replaceAllMapped(RegExp(r'£\s*(\d+(?:\.\d+)?)'), (m) => '${m[1]} ಪೌಂಡ್');
      s = s.replaceAllMapped(RegExp(r'¥\s*(\d+(?:\.\d+)?)'), (m) => '${m[1]} ಯೆನ್');
      s = s.replaceAllMapped(RegExp(r'¢\s*(\d+(?:\.\d+)?)'), (m) => '${m[1]} ಸೆಂಟ್ಸ್');
      s = s.replaceAllMapped(RegExp(r'(?:₱|PHP)\s*(\d+(?:\.\d+)?)', caseSensitive: false), (m) => '${m[1]} ಪಿಸೊ');

      // Standalone currency symbols
      s = s.replaceAll('₹', ' ರೂಪಾಯಿ ');
      s = s.replaceAll(RegExp(r'\bRs\.?\b', caseSensitive: false), ' ರೂಪಾಯಿ ');
      s = s.replaceAll('\$', ' ಡಾಲರ್ ');
      s = s.replaceAll('€', ' ಯೂರೋ ');
      s = s.replaceAll('£', ' ಪೌಂಡ್ ');
      s = s.replaceAll('¥', ' ಯೆನ್ ');
      s = s.replaceAll('¢', ' ಸೆಂಟ್ಸ್ ');
      s = s.replaceAll('₱', ' ಪಿಸೊ ');

      // Percentage & temperatures
      s = s.replaceAllMapped(RegExp(r'(\d+(?:\.\d+)?)\s*%'), (m) => '${m[1]} ಪ್ರತಿಶತ');
      s = s.replaceAllMapped(RegExp(r'(\d+(?:\.\d+)?)\s*(?:°C|℃)'), (m) => '${m[1]} ಡಿಗ್ರಿ ಸೆಲ್ಸಿಯಸ್');
      s = s.replaceAllMapped(RegExp(r'(\d+(?:\.\d+)?)\s*(?:°F|℉)'), (m) => '${m[1]} ಡಿಗ್ರಿ ಫ್ಯಾರನ್‌ಹೀಟ್');
      s = s.replaceAllMapped(RegExp(r'(\d+(?:\.\d+)?)\s*°'), (m) => '${m[1]} ಡಿಗ್ರಿ');
      s = s.replaceAll('%', ' ಪ್ರತಿಶತ ');

      // Medical & Packaging
      s = s.replaceAll(RegExp(r'\b(?:Rx|℞)\b', caseSensitive: false), ' ವೈದ್ಯಕೀಯ ಚೀಟಿ ');
      s = s.replaceAll('℞', ' ವೈದ್ಯಕೀಯ ಚೀಟಿ ');
      s = s.replaceAll(RegExp(r'\b(?:№|No\.)\s*(\d+)', caseSensitive: false), r' ಸಂಖ್ಯೆ $1 ');
      s = s.replaceAll('№', ' ಸಂಖ್ಯೆ ');

      // Math & symbols
      s = s.replaceAll(' + ', ' ಪ್ಲಸ್ ');
      s = s.replaceAll(' = ', ' ಸಮಾನ ');
      s = s.replaceAll(' ± ', ' ಪ್ಲಸ್ ಅಥವಾ ಮೈನಸ್ ');
      s = s.replaceAll(RegExp(r'(\d+)\s*[xX×]\s*(\d+)'), r'$1 ಗುಣಿಸು $2');
      s = s.replaceAll(' & ', ' ಮತ್ತು ');
      s = s.replaceAll(' @ ', ' ಅಟ್ ');
      s = s.replaceAll(RegExp(r'[✓✔]'), ' ಸರಿ ');
      s = s.replaceAll(RegExp(r'[✗✘]'), ' ತಪ್ಪು ');
      s = s.replaceAll('©', ' ಕೃತಿಸ್ವಾಮ್ಯ ');
      s = s.replaceAll('®', ' ನೋಂದಾಯಿತ ');
      s = s.replaceAll('™', ' ಟ್ರೇಡ್‌ಮಾರ್ಕ್ ');
    } else if (language == 'hi-IN') {
      // 1. Currency with amount
      s = s.replaceAllMapped(RegExp(r'(?:₹|Rs\.?|INR)\s*(\d+(?:\.\d+)?)', caseSensitive: false), (m) => '${m[1]} रुपये');
      s = s.replaceAllMapped(RegExp(r'\$\s*(\d+(?:\.\d+)?)'), (m) => '${m[1]} डॉलर');
      s = s.replaceAllMapped(RegExp(r'€\s*(\d+(?:\.\d+)?)'), (m) => '${m[1]} यूरो');
      s = s.replaceAllMapped(RegExp(r'£\s*(\d+(?:\.\d+)?)'), (m) => '${m[1]} पाउंड');
      s = s.replaceAllMapped(RegExp(r'¥\s*(\d+(?:\.\d+)?)'), (m) => '${m[1]} येन');
      s = s.replaceAllMapped(RegExp(r'¢\s*(\d+(?:\.\d+)?)'), (m) => '${m[1]} सेंट्स');
      s = s.replaceAllMapped(RegExp(r'(?:₱|PHP)\s*(\d+(?:\.\d+)?)', caseSensitive: false), (m) => '${m[1]} पेसो');

      // Standalone currency symbols
      s = s.replaceAll('₹', ' रुपये ');
      s = s.replaceAll(RegExp(r'\bRs\.?\b', caseSensitive: false), ' रुपये ');
      s = s.replaceAll('\$', ' डॉलर ');
      s = s.replaceAll('€', ' यूरो ');
      s = s.replaceAll('£', ' पाउंड ');
      s = s.replaceAll('¥', ' येन ');
      s = s.replaceAll('¢', ' सेंट्स ');
      s = s.replaceAll('₱', ' पेसो ');

      // Percentage & temperatures
      s = s.replaceAllMapped(RegExp(r'(\d+(?:\.\d+)?)\s*%'), (m) => '${m[1]} प्रतिशत');
      s = s.replaceAllMapped(RegExp(r'(\d+(?:\.\d+)?)\s*(?:°C|℃)'), (m) => '${m[1]} डिग्री सेल्सियस');
      s = s.replaceAllMapped(RegExp(r'(\d+(?:\.\d+)?)\s*(?:°F|℉)'), (m) => '${m[1]} डिग्री फारेनहाइट');
      s = s.replaceAllMapped(RegExp(r'(\d+(?:\.\d+)?)\s*°'), (m) => '${m[1]} डिग्री');
      s = s.replaceAll('%', ' प्रतिशत ');

      // Medical & Packaging
      s = s.replaceAll(RegExp(r'\b(?:Rx|℞)\b', caseSensitive: false), ' प्रिस्क्रिप्शन ');
      s = s.replaceAll('℞', ' प्रिस्क्रिप्शन ');
      s = s.replaceAll(RegExp(r'\b(?:№|No\.)\s*(\d+)', caseSensitive: false), r' नंबर $1 ');
      s = s.replaceAll('№', ' नंबर ');

      // Math & symbols
      s = s.replaceAll(' + ', ' प्लस ');
      s = s.replaceAll(' = ', ' बराबर ');
      s = s.replaceAll(' ± ', ' प्लस माइनस ');
      s = s.replaceAll(RegExp(r'(\d+)\s*[xX×]\s*(\d+)'), r'$1 गुणा $2');
      s = s.replaceAll(' & ', ' और ');
      s = s.replaceAll(' @ ', ' एट ');
      s = s.replaceAll(RegExp(r'[✓✔]'), ' सही ');
      s = s.replaceAll(RegExp(r'[✗✘]'), ' गलत ');
      s = s.replaceAll('©', ' कॉपीराइट ');
      s = s.replaceAll('®', ' पंजीकृत ');
      s = s.replaceAll('™', ' ट्रेडमार्क ');
    } else if (language == 'fil-PH' || language == 'tl-PH' || language == 'ceb-PH') {
      // Philippine Languages (Tagalog & Bisaya)
      s = s.replaceAllMapped(RegExp(r'(?:₱|PHP)\s*(\d+(?:\.\d+)?)', caseSensitive: false), (m) => '${m[1]} piso');
      s = s.replaceAllMapped(RegExp(r'\$\s*(\d+(?:\.\d+)?)'), (m) => '${m[1]} dolyar');
      s = s.replaceAllMapped(RegExp(r'€\s*(\d+(?:\.\d+)?)'), (m) => '${m[1]} Euros');
      s = s.replaceAllMapped(RegExp(r'(?:₹|Rs\.?|INR)\s*(\d+(?:\.\d+)?)', caseSensitive: false), (m) => '${m[1]} Rupees');

      s = s.replaceAll('₱', ' piso ');
      s = s.replaceAll('\$', ' dolyar ');
      s = s.replaceAll('₹', ' Rupees ');

      s = s.replaceAllMapped(RegExp(r'(\d+(?:\.\d+)?)\s*%'), (m) => '${m[1]} porsyento');
      s = s.replaceAllMapped(RegExp(r'(\d+(?:\.\d+)?)\s*(?:°C|℃)'), (m) => '${m[1]} degrees Celsius');
      s = s.replaceAllMapped(RegExp(r'(\d+(?:\.\d+)?)\s*°'), (m) => '${m[1]} degrees');
      s = s.replaceAll('%', ' porsyento ');

      s = s.replaceAll(RegExp(r'\b(?:Rx|℞)\b', caseSensitive: false), ' Prescription ');
      s = s.replaceAll('℞', ' Prescription ');
      s = s.replaceAll(RegExp(r'\b(?:№|No\.)\s*(\d+)', caseSensitive: false), r' Numero $1 ');

      s = s.replaceAll(' + ', ' plus ');
      s = s.replaceAll(' = ', ' equals ');
      s = s.replaceAll(' & ', ' at ');
      s = s.replaceAll(RegExp(r'[✓✔]'), ' Tama ');
      s = s.replaceAll(RegExp(r'[✗✘]'), ' Mali ');
      s = s.replaceAll('©', ' Copyright ');
      s = s.replaceAll('®', ' Registered ');
      s = s.replaceAll('™', ' Trademark ');
    } else {
      // English (en-IN / en-US / default)
      // 1. Currency with amount
      s = s.replaceAllMapped(RegExp(r'(?:₹|Rs\.?|INR)\s*(\d+(?:\.\d+)?)', caseSensitive: false), (m) => '${m[1]} Rupees');
      s = s.replaceAllMapped(RegExp(r'\$\s*(\d+(?:\.\d+)?)'), (m) => '${m[1]} Dollars');
      s = s.replaceAllMapped(RegExp(r'€\s*(\d+(?:\.\d+)?)'), (m) => '${m[1]} Euros');
      s = s.replaceAllMapped(RegExp(r'£\s*(\d+(?:\.\d+)?)'), (m) => '${m[1]} Pounds');
      s = s.replaceAllMapped(RegExp(r'¥\s*(\d+(?:\.\d+)?)'), (m) => '${m[1]} Yen');
      s = s.replaceAllMapped(RegExp(r'¢\s*(\d+(?:\.\d+)?)'), (m) => '${m[1]} cents');
      s = s.replaceAllMapped(RegExp(r'(?:₱|PHP)\s*(\d+(?:\.\d+)?)', caseSensitive: false), (m) => '${m[1]} Pesos');

      // Standalone currency symbols
      s = s.replaceAll('₹', ' Rupees ');
      s = s.replaceAll(RegExp(r'\bRs\.?\b', caseSensitive: false), ' Rupees ');
      s = s.replaceAll('\$', ' Dollars ');
      s = s.replaceAll('€', ' Euros ');
      s = s.replaceAll('£', ' Pounds ');
      s = s.replaceAll('¥', ' Yen ');
      s = s.replaceAll('¢', ' cents ');
      s = s.replaceAll('₱', ' Pesos ');

      // Percentage & temperatures
      s = s.replaceAllMapped(RegExp(r'(\d+(?:\.\d+)?)\s*%'), (m) => '${m[1]} percent');
      s = s.replaceAllMapped(RegExp(r'(\d+(?:\.\d+)?)\s*(?:°C|℃)'), (m) => '${m[1]} degrees Celsius');
      s = s.replaceAllMapped(RegExp(r'(\d+(?:\.\d+)?)\s*(?:°F|℉)'), (m) => '${m[1]} degrees Fahrenheit');
      s = s.replaceAllMapped(RegExp(r'(\d+(?:\.\d+)?)\s*°'), (m) => '${m[1]} degrees');
      s = s.replaceAll('%', ' percent ');

      // Medical & Packaging
      s = s.replaceAll(RegExp(r'\b(?:Rx|℞)\b', caseSensitive: false), ' Prescription ');
      s = s.replaceAll('℞', ' Prescription ');
      s = s.replaceAll(RegExp(r'\b(?:№|No\.)\s*(\d+)', caseSensitive: false), r' Number $1 ');
      s = s.replaceAll('№', ' Number ');

      // Math & symbols
      s = s.replaceAll(' + ', ' plus ');
      s = s.replaceAll(' = ', ' equals ');
      s = s.replaceAll(' ± ', ' plus or minus ');
      s = s.replaceAll(RegExp(r'(\d+)\s*[xX×]\s*(\d+)'), r'$1 times $2');
      s = s.replaceAll(' & ', ' and ');
      s = s.replaceAll(' @ ', ' at ');
      s = s.replaceAll(RegExp(r'[✓✔]'), ' Checked ');
      s = s.replaceAll(RegExp(r'[✗✘]'), ' Cross ');
      s = s.replaceAll('©', ' Copyright ');
      s = s.replaceAll('®', ' Registered ');
      s = s.replaceAll('™', ' Trademark ');
    }

    return s;
  }

  /// Normalizes packaging, expiration, manufacturing, and label terms across all 5 languages.
  static String _normalizePackagingAndLabels(String text, String language) {
    String s = text;

    if (language == 'kn-IN') {
      s = s.replaceAll(RegExp(r'\b(?:EXP|EXPIRY)(?:\s*DATE)?\s*[:\-]\s*', caseSensitive: false), 'ಅಂತ್ಯ ದಿನಾಂಕ: ');
      s = s.replaceAll(RegExp(r'\bMFG(?:\s*DATE)?\s*[:\-]\s*', caseSensitive: false), 'ತಯಾರಿಕಾ ದಿನಾಂಕ: ');
      s = s.replaceAll(RegExp(r'\bBATCH(?:\s*NO)?\s*[:\-]\s*', caseSensitive: false), 'ಬ್ಯಾಚ್ ಸಂಖ್ಯೆ: ');
      s = s.replaceAll(RegExp(r'\bQTY\s*[:\-]\s*', caseSensitive: false), 'ಪ್ರಮಾಣ: ');
      s = s.replaceAll(RegExp(r'\bTOTAL\s*[:\-]\s*', caseSensitive: false), 'ಒಟ್ಟು: ');
      s = s.replaceAll(RegExp(r'\bSUBTOTAL\s*[:\-]\s*', caseSensitive: false), 'ಉಪ ಒಟ್ಟು: ');
      s = s.replaceAll(RegExp(r'\bMRP\s*[:\-]\s*', caseSensitive: false), 'ಗರಿಷ್ಠ ಮಾರಾಟ ಬೆಲೆ: ');
    } else if (language == 'hi-IN') {
      s = s.replaceAll(RegExp(r'\b(?:EXP|EXPIRY)(?:\s*DATE)?\s*[:\-]\s*', caseSensitive: false), 'समाप्ति तिथि: ');
      s = s.replaceAll(RegExp(r'\bMFG(?:\s*DATE)?\s*[:\-]\s*', caseSensitive: false), 'निर्माण तिथि: ');
      s = s.replaceAll(RegExp(r'\bBATCH(?:\s*NO)?\s*[:\-]\s*', caseSensitive: false), 'बैच संख्या: ');
      s = s.replaceAll(RegExp(r'\bQTY\s*[:\-]\s*', caseSensitive: false), 'मात्रा: ');
      s = s.replaceAll(RegExp(r'\bTOTAL\s*[:\-]\s*', caseSensitive: false), 'कुल: ');
      s = s.replaceAll(RegExp(r'\bSUBTOTAL\s*[:\-]\s*', caseSensitive: false), 'उप-योग: ');
      s = s.replaceAll(RegExp(r'\bMRP\s*[:\-]\s*', caseSensitive: false), 'अधिकतम खुदरा मूल्य: ');
    } else if (language == 'fil-PH' || language == 'tl-PH') {
      s = s.replaceAll(RegExp(r'\b(?:EXP|EXPIRY)(?:\s*DATE)?\s*[:\-]\s*', caseSensitive: false), 'Petsa ng pagkapaso: ');
      s = s.replaceAll(RegExp(r'\bMFG(?:\s*DATE)?\s*[:\-]\s*', caseSensitive: false), 'Petsa ng pagkakagawa: ');
      s = s.replaceAll(RegExp(r'\bBATCH(?:\s*NO)?\s*[:\-]\s*', caseSensitive: false), 'Numero ng batch: ');
      s = s.replaceAll(RegExp(r'\bQTY\s*[:\-]\s*', caseSensitive: false), 'Dami: ');
      s = s.replaceAll(RegExp(r'\bTOTAL\s*[:\-]\s*', caseSensitive: false), 'Kabuuan: ');
    } else if (language == 'ceb-PH') {
      s = s.replaceAll(RegExp(r'\b(?:EXP|EXPIRY)(?:\s*DATE)?\s*[:\-]\s*', caseSensitive: false), 'Petsa sa pagkapaso: ');
      s = s.replaceAll(RegExp(r'\bMFG(?:\s*DATE)?\s*[:\-]\s*', caseSensitive: false), 'Petsa sa pagbuhat: ');
      s = s.replaceAll(RegExp(r'\bBATCH(?:\s*NO)?\s*[:\-]\s*', caseSensitive: false), 'Numero sa batch: ');
      s = s.replaceAll(RegExp(r'\bQTY\s*[:\-]\s*', caseSensitive: false), 'Kadamuon: ');
      s = s.replaceAll(RegExp(r'\bTOTAL\s*[:\-]\s*', caseSensitive: false), 'Tanan: ');
    } else {
      // English (en-IN, en-US)
      s = s.replaceAll(RegExp(r'\b(?:EXP|EXPIRY)(?:\s*DATE)?\s*[:\-]\s*', caseSensitive: false), 'Expiry date: ');
      s = s.replaceAll(RegExp(r'\bMFG(?:\s*DATE)?\s*[:\-]\s*', caseSensitive: false), 'Manufacturing date: ');
      s = s.replaceAll(RegExp(r'\bBATCH(?:\s*NO)?\s*[:\-]\s*', caseSensitive: false), 'Batch number: ');
      s = s.replaceAll(RegExp(r'\bQTY\s*[:\-]\s*', caseSensitive: false), 'Quantity: ');
      s = s.replaceAll(RegExp(r'\bMRP\s*[:\-]\s*', caseSensitive: false), 'Maximum retail price: ');
    }

    return s;
  }

  /// Expands currency, math, smart units, contact numbers, PIN/postal codes,
  /// packaging labels, and educational/technical acronyms into natural spoken language for TTS.
  static String expandForSpeech(String text, String language) {
    if (text.trim().isEmpty) return text;

    String s = text;

    // 1. Branch & Tech Acronyms (e.g. AI-ML -> A I M L / ಎ ಐ ಎಂ ಎಲ್ / एआई एमएल, never "AI millileter")
    s = _normalizeBranchAndAcronyms(s, language);

    // 1b. Packaging & Label terms (e.g. EXP DATE: -> Expiry date: / Petsa ng pagkapaso: / ಅಂತ್ಯ ದಿನಾಂಕ: )
    s = _normalizePackagingAndLabels(s, language);

    // 1c. Phonetic protection for Bisaya 'usa' (meaning "One" / 1) so TTS engines
    // never misread it as the country acronym "U-S-A"
    if (language == 'ceb-PH') {
      s = s
          .replaceAllMapped(RegExp(r'\bUsa\b'), (m) => 'Oosa')
          .replaceAllMapped(RegExp(r'\busa\b'), (m) => 'oosa');
    }

    // 2. Smart units of measurement (e.g. 500ml -> 500 milliliters / 500 ಮಿಲಿಲೀಟರ್, 10kg -> 10 kilograms)
    s = _normalizeSmartUnits(s, language);

    // 3. Contact & Phone numbers (formats into spaced digit groups with pauses so TTS never reads in billions)
    s = _normalizeContactAndPhoneNumbers(s, language);

    // 4. PIN codes, ZIP codes, and Postal codes (reads digit-by-digit)
    s = _normalizePinAndPostalCodes(s, language);

    // 5. Long number sequences (Aadhaar 12-digit, Card 16-digit, 7+ digits)
    s = _normalizeLongDigitSequences(s, language);

    // 6. Currency, math, and everyday symbols
    s = _normalizeSymbolsAndCurrency(s, language);

    // Collapse extra whitespaces cleanly
    return s.replaceAll(RegExp(r'\s+'), ' ').trim();
  }
}

