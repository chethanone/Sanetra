import 'currency_model_service.dart';
import 'currency_region.dart';
import 'currency_safety_evaluator.dart';
import 'php_currency_speech_formatter.dart';
import 'tagalog_number_normalizer.dart';

/// Tagalog (Filipino) currency speech formatter for Philippine Peso (`fil-PH`).
class TagalogCurrencySpeechFormatter {
  const TagalogCurrencySpeechFormatter._();

  /// Format an integer [totalSentimo] amount into natural Tagalog peso/sentimo words.
  static String formatSentimoAmountTagalog(int totalSentimo) {
    if (totalSentimo <= 0) return 'walang piso';
    final pesos = totalSentimo ~/ 100;
    final sentimo = totalSentimo % 100;

    if (pesos == 0) {
      final sentimoWords = TagalogNumberNormalizer.numberToTagalogWords(sentimo);
      final linked = TagalogNumberNormalizer.withLigature(sentimoWords);
      return '$linked sentimo';
    }

    final pesoWords = TagalogNumberNormalizer.numberToTagalogWords(pesos);
    final pesoPart = '${TagalogNumberNormalizer.withLigature(pesoWords)} piso';

    if (sentimo == 0) return pesoPart;
    final sentimoWords = TagalogNumberNormalizer.numberToTagalogWords(sentimo);
    final linkedSentimo = TagalogNumberNormalizer.withLigature(sentimoWords);
    return '$pesoPart at $linkedSentimo sentimo';
  }

  /// Format a single grouped Philippine currency item in Tagalog.
  static String formatTagalogGroup(String denomination, int count) {
    final upper = denomination.toUpperCase();
    final sentimo = kPhpSentimoValues[upper] ?? 0;
    final countWords = TagalogNumberNormalizer.numberToTagalogWords(count);

    if (upper == 'PHP_OLD_DEMONETIZED') {
      return 'lumang perang papel na hindi na maaaring gamitin';
    }

    final isCoin = upper.startsWith('PHP_COIN_');
    final isPolymer = upper.startsWith('PHP_POLYMER_');

    // Denomination wording with ligature
    final String itemWording;
    switch (upper) {
      case 'PHP_PAPER_20':
        itemWording = 'dalawampung pisong papel';
        break;
      case 'PHP_PAPER_50':
        itemWording = 'limampung pisong papel';
        break;
      case 'PHP_PAPER_100':
        itemWording = 'isang daang pisong papel';
        break;
      case 'PHP_PAPER_200':
        itemWording = 'dalawang daang pisong papel';
        break;
      case 'PHP_PAPER_500':
        itemWording = 'limang daang pisong papel';
        break;
      case 'PHP_PAPER_1000':
        itemWording = 'isang libong pisong papel';
        break;
      case 'PHP_POLYMER_50':
        itemWording = 'limampung pisong polymer na papel';
        break;
      case 'PHP_POLYMER_100':
        itemWording = 'isang daang pisong polymer na papel';
        break;
      case 'PHP_POLYMER_500':
        itemWording = 'limang daang pisong polymer na papel';
        break;
      case 'PHP_POLYMER_1000':
        itemWording = 'isang libong pisong polymer na papel';
        break;
      case 'PHP_COIN_1_PISO':
        itemWording = 'isang pisong barya';
        break;
      case 'PHP_COIN_5_PISO':
        itemWording = 'limang pisong barya';
        break;
      case 'PHP_COIN_10_PISO':
        itemWording = 'sampung pisong barya';
        break;
      case 'PHP_COIN_20_PISO':
        itemWording = 'dalawampung pisong barya';
        break;
      case 'PHP_COIN_025_SENTIMO':
        itemWording = "dalawampu't limang sentimong barya";
        break;
      default:
        final amount = formatSentimoAmountTagalog(sentimo);
        final unit = isCoin ? 'barya' : (isPolymer ? 'polymer na papel' : 'papel');
        itemWording = '$amount $unit';
    }

    if (count == 1) {
      if (itemWording.startsWith('isang ') || itemWording.startsWith('dalawampu')) {
        return itemWording;
      }
      return 'isang $itemWording';
    }

    final countLinked = TagalogNumberNormalizer.withLigature(countWords);
    return '$countLinked $itemWording';
  }

  static String _capitalize(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  static String _joinList(List<String> items) {
    if (items.isEmpty) return '';
    if (items.length == 1) return items.first;
    if (items.length == 2) return '${items[0]} at ${items[1]}';
    return '${items.sublist(0, items.length - 1).join(', ')}, at ${items.last}';
  }

  /// Format a PHP [assessment] in natural Tagalog (Filipino) strictly using
  /// Philippine currency classes and exact integer sentimo totals.
  static String formatAssessmentTagalog(
    CurrencySafetyAssessment assessment, {
    bool hadForeignRejected = false,
  }) {
    final bool isInvalid = assessment.reasons.contains('INVALID_CURRENCY_DETECTED') ||
        assessment.reasons.contains('FOREIGN_CURRENCY_DETECTED') ||
        assessment.spokenMessage == 'Invalid' ||
        assessment.screenedDetections.any((d) => d.denomination == 'INVALID');
    final bool isUnrecognised = assessment.reasons.contains('UNRECOGNISED_CURRENCY') ||
        assessment.reasons.contains('IDENTITY_UNKNOWN') ||
        assessment.spokenMessage.contains('Unrecognised') ||
        assessment.screenedDetections.any((d) => d.denomination == 'UNRECOGNISED');

    if (isInvalid) {
      return 'Hindi wasto';
    }

    if (isUnrecognised) {
      return 'Hindi makilala ang pera. Hawakan nang maayos at subukang muli.';
    }

    final phpOnly = filterDetectionsForRegion(
      assessment.screenedDetections,
      CurrencyRegion.php,
    );

    if (phpOnly.isEmpty) {
      if (hadForeignRejected || assessment.screenedDetections.isNotEmpty) {
        return 'Hindi ito pera ng Pilipinas. Pakisuyong magpakita ng perang piso.';
      }
      if (assessment.status == AnnouncementSafetyStatus.conflictingOrUncertain) {
        if (assessment.reasons.contains('TRUNCATED_OR_OCCLUDED_NOTE') ||
            assessment.reasons.contains('HAND_OCCLUDED_SPLIT_DISAGREEMENT')) {
          return 'Natatakpan o hindi buo ang perang papel. Pakisuyong ipakita nang buo ang pera.';
        }
        if (assessment.reasons.contains('MERGED_BOX_SUSPECTED') ||
            assessment.reasons.contains('UNCERTAIN_COUNT') ||
            assessment.reasons.contains('OVERLAPPING_BANKNOTES')) {
          return 'Hindi malinaw o magkapatong ang mga pera. Pakisuyong paghiwa-hiwalayin ang mga ito at subukang muli.';
        }
        return 'Hindi tiyak ang halaga ng pera. Pakisuyong ayusin ang ilaw o anggulo at subukang muli.';
      }
      return 'Walang nakitang pera ng Pilipinas. Pakisuyong ilapit nang kaunti.';
    }

    if (assessment.status == AnnouncementSafetyStatus.conflictingOrUncertain) {
      if (assessment.reasons.contains('TRUNCATED_OR_OCCLUDED_NOTE') ||
          assessment.reasons.contains('HAND_OCCLUDED_SPLIT_DISAGREEMENT')) {
        return 'Natatakpan o hindi buo ang perang papel. Pakisuyong ipakita nang buo ang pera.';
      }
      if (assessment.reasons.contains('MERGED_BOX_SUSPECTED') ||
          assessment.reasons.contains('UNCERTAIN_COUNT') ||
          assessment.reasons.contains('OVERLAPPING_BANKNOTES')) {
        return 'Hindi malinaw o magkapatong ang mga pera. Pakisuyong paghiwa-hiwalayin ang mga ito at subukang muli.';
      }
      return 'Hindi tiyak ang halaga ng pera. Pakisuyong ayusin ang ilaw o anggulo at subukang muli.';
    }

    final demonetized = phpOnly
        .where((d) => d.denomination.toUpperCase() == 'PHP_OLD_DEMONETIZED')
        .toList();
    final spendable = phpOnly
        .where((d) => d.denomination.toUpperCase() != 'PHP_OLD_DEMONETIZED')
        .toList();

    if (spendable.isEmpty && demonetized.isNotEmpty) {
      return 'Babala: lumang perang papel na hindi na maaaring gamitin. Hindi ito kasama sa kabuuan.';
    }

    if (assessment.status == AnnouncementSafetyStatus.tentativeSingle) {
      final d = spendable.first;
      final item = formatTagalogGroup(d.denomination, 1);
      return 'Posibleng $item, ngunit hindi pa kumpirmado. Hawakan nang maayos sa maliwanag na ilaw at subukang muli.';
    }

    // Aggregate spendable counts by internal class
    final counts = <String, int>{};
    int totalSentimo = 0;
    for (final d in spendable) {
      final key = d.denomination.toUpperCase();
      counts[key] = (counts[key] ?? 0) + 1;
      totalSentimo += kPhpSentimoValues[key] ?? 0;
    }

    final parts = <String>[];
    counts.forEach((denom, count) {
      parts.add(formatTagalogGroup(denom, count));
    });

    final String base;
    if (spendable.length == 1) {
      base = '${_capitalize(parts.first)}.';
    } else {
      final totalWords = formatSentimoAmountTagalog(totalSentimo);
      base = '${_capitalize(_joinList(parts))}. Kabuuan, $totalWords.';
    }

    if (demonetized.isNotEmpty) {
      return '$base Babala: may lumang perang papel na hindi na maaaring gamitin at hindi kasama sa kabuuan.';
    }
    return base;
  }
}
