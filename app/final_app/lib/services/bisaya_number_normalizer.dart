import 'currency_model_service.dart';
import 'currency_safety_evaluator.dart';
import 'php_currency_speech_formatter.dart';

/// Pure-Cebuano (Bisaya) number-to-words normalizer and natural currency speech
/// formatter for `ceb-PH`.
///
/// Converts numeric values into fluent, understandable Cebuano words for continuous
/// text-to-speech synthesis, supporting banknote and coin denominations, counts,
/// totals, safety states, and explicit invalid/unrecognised handling.
class BisayaNumberNormalizer {
  const BisayaNumberNormalizer._();

  static const List<String> _units = [
    'wala',
    'usa',
    'duha',
    'tulo',
    'upat',
    'lima',
    'unom',
    'pito',
    'walo',
    'siyam',
    'napulo',
  ];

  static const List<String> _tens = [
    '',
    'napulo',
    'kawhaan',
    'katloan',
    'kap-atan',
    'kalim-an',
    'kan-uman',
    'kapitoan',
    'kawaloan',
    'kasiyaman',
  ];

  /// Convert a non-negative integer [n] (`0..999,999`) into Cebuano words.
  static String numberToCebuanoWords(int n) {
    if (n < 0) return 'menos ${numberToCebuanoWords(-n)}';
    if (n <= 10) return _units[n];
    if (n < 20) {
      return "napulo'g ${_units[n - 10]}";
    }
    if (n < 100) {
      final t = n ~/ 10;
      final u = n % 10;
      return u == 0 ? _tens[t] : '${_tens[t]} ug ${_units[u]}';
    }
    if (n < 1000) {
      final h = n ~/ 100;
      final rem = n % 100;
      final hPart = '${_units[h]} ka gatos';
      return rem == 0 ? hPart : '$hPart ug ${numberToCebuanoWords(rem)}';
    }
    if (n < 1000000) {
      final k = n ~/ 1000;
      final rem = n % 1000;
      final kPart = '${numberToCebuanoWords(k)} ka libo';
      return rem == 0 ? kPart : '$kPart ug ${numberToCebuanoWords(rem)}';
    }
    return n.toString();
  }

  /// Format a single grouped Philippine currency denomination in Cebuano, e.g.
  /// `(PHP_PAPER_100, 100, 2)` -> `"duha ka usa ka gatos ka piso nga papel"`.
  static String formatBisayaGroup(String denomination, int value, int count) {
    return PhpCurrencySpeechFormatter.formatPhpGroup(denomination, count);
  }

  static String _capitalize(String s) {
    if (s.isEmpty) return s;
    return s[0].toUpperCase() + s.substring(1);
  }

  /// Format [assessment] into natural, understandable Cebuano (Bisaya) currency speech
  /// strictly using Philippine Peso notes and coins with identical safety mechanisms.
  static String formatAssessmentBisaya(CurrencySafetyAssessment assessment) {
    return PhpCurrencySpeechFormatter.formatAssessmentPhp(assessment);
  }
}
