import 'currency_model_service.dart';
import 'currency_safety_evaluator.dart';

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
    final upper = denomination.toUpperCase();
    if (upper == 'PHP_OLD_DEMONETIZED') {
      return 'karaang kwarta nga dili na magamit';
    }
    final bool isSentimo = upper.contains('SENTIMO');
    final bool isCoin = upper.contains('COIN') || isSentimo;
    final bool isPolymer = upper.contains('POLYMER');
    final String countWords = numberToCebuanoWords(count);

    if (isSentimo) {
      final sentimoVal = value > 0 && value < 100 ? value : 25;
      final sentimoWords = numberToCebuanoWords(sentimoVal);
      return '$countWords ka $sentimoWords ka sentimo nga sensilyo';
    }

    final String denomWords = numberToCebuanoWords(value);
    final String unit = isCoin
        ? 'sensilyo'
        : (isPolymer ? 'polymer nga papel' : 'papel');
    return '$countWords ka $denomWords ka piso nga $unit';
  }

  static String _capitalize(String s) {
    if (s.isEmpty) return s;
    return s[0].toUpperCase() + s.substring(1);
  }

  static String _joinBisayaList(List<String> items) {
    if (items.isEmpty) return '';
    if (items.length == 1) return items.first;
    if (items.length == 2) return '${items[0]} ug ${items[1]}';
    return '${items.sublist(0, items.length - 1).join(', ')}, ug ${items.last}';
  }

  static ({Map<String, int> counts, Map<String, int> values}) _aggregate(
    List<CurrencyDetection> detections,
  ) {
    final counts = <String, int>{};
    final values = <String, int>{};
    for (final d in detections) {
      counts[d.denomination] = (counts[d.denomination] ?? 0) + 1;
      values[d.denomination] = d.value;
    }
    return (counts: counts, values: values);
  }

  /// Format [assessment] into natural, understandable Cebuano (Bisaya) currency speech
  /// strictly using Philippine Peso notes and coins with identical safety mechanisms.
  static String formatAssessmentBisaya(CurrencySafetyAssessment assessment) {
    final bool isInvalid = assessment.reasons.contains('INVALID_CURRENCY_DETECTED') ||
        assessment.reasons.contains('FOREIGN_CURRENCY_DETECTED') ||
        assessment.spokenMessage == 'Invalid' ||
        assessment.screenedDetections.any((d) => d.denomination == 'INVALID');
    final bool isUnrecognised = assessment.reasons.contains('UNRECOGNISED_CURRENCY') ||
        assessment.reasons.contains('IDENTITY_UNKNOWN') ||
        assessment.spokenMessage.contains('Unrecognised') ||
        assessment.screenedDetections.any((d) => d.denomination == 'UNRECOGNISED');

    if (isInvalid) {
      return 'Dili balido';
    }

    switch (assessment.status) {
      case AnnouncementSafetyStatus.empty:
        if (isUnrecognised) {
          return 'Wala mailhi nga kwarta. Palihug hupti og tarong ug sulayi pag-usab.';
        }
        return 'Walay kwarta nga nakita. Palihug ipaduol pa gamay.';
      case AnnouncementSafetyStatus.conflictingOrUncertain:
        if (isUnrecognised) {
          return 'Wala mailhi nga kwarta. Palihug hupti og tarong ug sulayi pag-usab.';
        }
        if (assessment.reasons.contains('MERGED_BOX_SUSPECTED') ||
            assessment.reasons.contains('UNCERTAIN_COUNT') ||
            assessment.reasons.contains('OVERLAPPING_BANKNOTES')) {
          return 'Dili klaro o nagpatong ang mga kwarta. Palihug ibulag kini ug sulayi pag-usab.';
        }
        return 'Nagkasumpaki ang kantidad sa kwarta. Palihug usba ang suga o anggulo ug sulayi pag-usab.';
      case AnnouncementSafetyStatus.tentativeSingle:
        if (isUnrecognised) {
          return 'Wala mailhi nga kwarta. Palihug hupti og tarong ug sulayi pag-usab.';
        }
        final d = assessment.screenedDetections.first;
        final item = formatBisayaGroup(d.denomination, d.value, 1);
        return 'Posibleng $item, apan dili pa kumpirmado. Hupti og tarong sa hayag nga suga ug sulayi pag-usab.';
      case AnnouncementSafetyStatus.confirmedSingle:
        final d = assessment.screenedDetections.first;
        return '${_capitalize(formatBisayaGroup(d.denomination, d.value, 1))}.';
      case AnnouncementSafetyStatus.confirmedMultiple:
        final demonetized = assessment.screenedDetections
            .where((d) => d.denomination.toUpperCase() == 'PHP_OLD_DEMONETIZED')
            .toList();
        final spendable = assessment.screenedDetections
            .where((d) => d.denomination.toUpperCase() != 'PHP_OLD_DEMONETIZED')
            .toList();

        if (spendable.isEmpty && demonetized.isNotEmpty) {
          return 'Pahimangno: karaang papel nga kwarta nga dili na magamit. Wala kini giapil sa kinatibuk-an.';
        }

        final agg = _aggregate(spendable.isNotEmpty ? spendable : assessment.screenedDetections);
        final parts = <String>[];
        agg.counts.forEach((denom, count) {
          final val = agg.values[denom] ?? 0;
          parts.add(formatBisayaGroup(denom, val, count));
        });
        final total =
            assessment.confirmedTotalRupees ?? assessment.visibleDetectedSumRupees;
        final totalWords = numberToCebuanoWords(total);
        final base = '${_capitalize(_joinBisayaList(parts))}. Kinatibuk-an, $totalWords ka piso.';
        if (demonetized.isNotEmpty) {
          return '$base Pahimangno: may karaang kwarta nga dili na magamit ug wala giapil sa kinatibuk-an.';
        }
        return base;
    }
  }
}
