/// Pure-Tagalog (Filipino) number-to-words normalizer and ligature builder.
class TagalogNumberNormalizer {
  const TagalogNumberNormalizer._();

  static const List<String> _units = [
    'wala',
    'isa',
    'dalawa',
    'tatlo',
    'apat',
    'lima',
    'anim',
    'pito',
    'walo',
    'siyam',
    'sampu',
  ];

  static const List<String> _teens = [
    'sampu',
    'labing-isa',
    'labindalawa',
    'labintatlo',
    'labing-apat',
    'labinlima',
    'labing-anim',
    'labimpito',
    'labingwalo',
    'labinsiyam',
  ];

  static const List<String> _tens = [
    '',
    'sampu',
    'dalawampu',
    'tatlumpu',
    'apatnapu',
    'limampu',
    'animnapu',
    'pitumpu',
    'walumpu',
    'siyamnapu',
  ];

  /// Convert a non-negative integer [n] (`0..999,999`) into Tagalog words.
  static String numberToTagalogWords(int n) {
    if (n < 0) return 'minus ${numberToTagalogWords(-n)}';
    if (n <= 10) return _units[n];
    if (n < 20) return _teens[n - 10];
    if (n < 100) {
      final t = n ~/ 10;
      final u = n % 10;
      return u == 0 ? _tens[t] : "${_tens[t]}'t ${_units[u]}";
    }
    if (n < 1000) {
      final h = n ~/ 100;
      final rem = n % 100;
      final String hPrefix;
      if (h == 1) {
        hPrefix = 'isang daan';
      } else if (h == 4 || h == 6) {
        hPrefix = '${_units[h]} na raan';
      } else {
        hPrefix = '${withLigature(_units[h])} daan';
      }
      return rem == 0 ? hPrefix : '$hPrefix at ${numberToTagalogWords(rem)}';
    }
    if (n < 1000000) {
      final k = n ~/ 1000;
      final rem = n % 1000;
      final kPrefix = k == 1 ? 'isang libo' : '${withLigature(numberToTagalogWords(k))} libo';
      return rem == 0 ? kPrefix : '$kPrefix at ${numberToTagalogWords(rem)}';
    }
    return n.toString();
  }

  /// Attach the proper Tagalog grammatical ligature (`-ng` or `na`).
  static String withLigature(String word) {
    if (word.isEmpty) return word;
    final lastChar = word[word.length - 1].toLowerCase();
    if ('aeiou'.contains(lastChar)) {
      return '${word}ng';
    }
    if (lastChar == 'n') {
      return '${word}g';
    }
    return '$word na';
  }

  /// Attach the proper Tagalog ligature to a noun.
  static String withNoun(String numberWord, String noun) {
    final linked = withLigature(numberWord);
    return '$linked $noun';
  }
}
