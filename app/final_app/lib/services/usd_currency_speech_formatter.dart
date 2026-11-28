import 'currency_model_service.dart';
import 'currency_region.dart';
import 'currency_safety_evaluator.dart';
import 'currency_speech_formatter.dart';

/// Formats US Currency detections into natural, grammatically correct American English speech.
///
/// Uses exact integer-cent arithmetic (`100 cents = $1.00`) to guarantee zero
/// floating-point accumulation or roundoff errors.
class UsdCurrencySpeechFormatter {
  const UsdCurrencySpeechFormatter._();

  /// Format an integer [totalCents] amount into natural English dollar/cent words.
  ///
  /// Examples:
  /// - `25` -> `"twenty-five cents"`
  /// - `100` -> `"one dollar"`
  /// - `101` -> `"one dollar and one cent"`
  /// - `2025` -> `"twenty dollars and twenty-five cents"`
  /// - `5000` -> `"fifty dollars"`
  static String formatCentsAmountEnglish(int totalCents) {
    if (totalCents <= 0) return 'zero dollars';
    final dollars = totalCents ~/ 100;
    final cents = totalCents % 100;

    if (dollars == 0) {
      if (cents == 1) return 'one cent';
      final centsWords = CurrencySpeechFormatter.numberToEnglishWords(cents);
      return '$centsWords cents';
    }

    final dollarWords = CurrencySpeechFormatter.numberToEnglishWords(dollars);
    final dollarUnit = dollars == 1 ? 'dollar' : 'dollars';
    final dollarPart = '$dollarWords $dollarUnit';

    if (cents == 0) return dollarPart;

    if (cents == 1) return '$dollarPart and one cent';
    final centsWords = CurrencySpeechFormatter.numberToEnglishWords(cents);
    return '$dollarPart and $centsWords cents';
  }

  /// Format a display string like `$1.25` or `$20` using integer cents math.
  static String formatDollarDisplay(int totalCents) {
    final dollars = totalCents ~/ 100;
    final cents = totalCents % 100;
    if (cents == 0) return '\$$dollars';
    final cStr = cents.toString().padLeft(2, '0');
    return '\$$dollars.$cStr';
  }

  /// Format a single denomination group in US English (e.g. "one 20-dollar bill", "two quarters").
  static String formatUsdGroup(String denomination, int count) {
    final upper = denomination.toUpperCase();
    final countWord = CurrencySpeechFormatter.numberToEnglishWords(count);

    switch (upper) {
      // Banknotes
      case 'USD_1':
        return count == 1 ? 'one 1-dollar bill' : '$countWord 1-dollar bills';
      case 'USD_2':
        return count == 1 ? 'one 2-dollar bill' : '$countWord 2-dollar bills';
      case 'USD_5':
        return count == 1 ? 'one 5-dollar bill' : '$countWord 5-dollar bills';
      case 'USD_10':
        return count == 1 ? 'one 10-dollar bill' : '$countWord 10-dollar bills';
      case 'USD_20':
        return count == 1 ? 'one 20-dollar bill' : '$countWord 20-dollar bills';
      case 'USD_50':
        return count == 1 ? 'one 50-dollar bill' : '$countWord 50-dollar bills';
      case 'USD_100':
        return count == 1 ? 'one 100-dollar bill' : '$countWord 100-dollar bills';

      // Coins
      case 'USD_COIN_1_CENT':
        return count == 1 ? 'one penny' : '$countWord pennies';
      case 'USD_COIN_5_CENT':
        return count == 1 ? 'one nickel' : '$countWord nickels';
      case 'USD_COIN_10_CENT':
        return count == 1 ? 'one dime' : '$countWord dimes';
      case 'USD_COIN_25_CENT':
        return count == 1 ? 'one quarter' : '$countWord quarters';
      case 'USD_COIN_50_CENT':
        return count == 1 ? 'one half dollar' : '$countWord half dollars';
      case 'USD_COIN_1_DOLLAR':
        return count == 1 ? 'one dollar coin' : '$countWord dollar coins';

      default:
        final cents = kUsdCentsValues[upper] ?? 0;
        final amount = formatCentsAmountEnglish(cents);
        return '$countWord $amount';
    }
  }

  /// Build spoken American English for a [CurrencySafetyAssessment].
  static String formatAssessmentUsd(CurrencySafetyAssessment assessment) {
    // 1. Isolate strictly USD detections
    final usdOnly = assessment.screenedDetections
        .where((d) => isDenominationAllowedForRegion(d.denomination, CurrencyRegion.usd))
        .toList();

    final hadForeignRejected = assessment.screenedDetections
        .any((d) => !isDenominationAllowedForRegion(d.denomination, CurrencyRegion.usd));

    if (usdOnly.isEmpty) {
      if (hadForeignRejected || assessment.screenedDetections.isNotEmpty) {
        return 'Not United States currency. Please show US dollar bills or coins.';
      }
      if (assessment.status == AnnouncementSafetyStatus.conflictingOrUncertain) {
        if (assessment.reasons.contains('TRUNCATED_OR_OCCLUDED_NOTE') ||
            assessment.reasons.contains('HAND_OCCLUDED_SPLIT_DISAGREEMENT')) {
          return 'Bill is partially covered or cut off. Please show the entire note.';
        }
        if (assessment.reasons.contains('MERGED_BOX_SUSPECTED') ||
            assessment.reasons.contains('UNCERTAIN_COUNT') ||
            assessment.reasons.contains('OVERLAPPING_BANKNOTES')) {
          return 'Notes are overlapping or unclear. Please separate them and try again.';
        }
        return 'Amount uncertain. Adjust lighting or angle and try again.';
      }
      return 'No US currency detected. Please hold closer.';
    }

    if (assessment.status == AnnouncementSafetyStatus.conflictingOrUncertain) {
      if (assessment.reasons.contains('TRUNCATED_OR_OCCLUDED_NOTE') ||
          assessment.reasons.contains('HAND_OCCLUDED_SPLIT_DISAGREEMENT')) {
        return 'Bill is partially covered or cut off. Please show the entire note.';
      }
      if (assessment.reasons.contains('MERGED_BOX_SUSPECTED') ||
          assessment.reasons.contains('UNCERTAIN_COUNT') ||
          assessment.reasons.contains('OVERLAPPING_BANKNOTES')) {
        return 'Notes are overlapping or unclear. Please separate them and try again.';
      }
      return 'Amount uncertain. Adjust lighting or angle and try again.';
    }

    if (assessment.status == AnnouncementSafetyStatus.tentativeSingle) {
      final d = usdOnly.first;
      final item = formatUsdGroup(d.denomination, 1);
      return 'Possibly $item, but unconfirmed. Hold steady in good lighting.';
    }

    // Confirmed detections
    final counts = <String, int>{};
    var totalCents = 0;
    for (final d in usdOnly) {
      final key = d.denomination.toUpperCase();
      counts[key] = (counts[key] ?? 0) + 1;
      totalCents += kUsdCentsValues[key] ?? 0;
    }

    // Format individual groups
    final parts = <String>[];
    counts.forEach((denom, count) {
      final isCoin = denom.startsWith('USD_COIN_');
      if (count == 1 && isCoin && counts.length == 1) {
        // Single coin: e.g. "One quarter, 25 cents."
        final centVal = kUsdCentsValues[denom] ?? 0;
        final name = formatUsdGroup(denom, 1);
        final amt = formatCentsAmountEnglish(centVal);
        parts.add('$name, $amt');
      } else {
        parts.add(formatUsdGroup(denom, count));
      }
    });

    if (usdOnly.length == 1) {
      return '${_capitalize(parts.first)}.';
    }

    final String itemized;
    if (parts.length == 1) {
      itemized = parts[0];
    } else if (parts.length == 2) {
      itemized = '${parts[0]} and ${parts[1]}';
    } else {
      final allExceptLast = parts.sublist(0, parts.length - 1).join(', ');
      itemized = '$allExceptLast, and ${parts.last}';
    }

    final totalStr = formatCentsAmountEnglish(totalCents);
    return '${_capitalize(itemized)}. Total, $totalStr.';
  }

  static String _capitalize(String s) {
    if (s.isEmpty) return s;
    return s[0].toUpperCase() + s.substring(1);
  }
}
