/// Letters that sort as another one, after ICU's rules for English and Arabic.
const _folds = {
  'a': 'àáâãäåāăąǎǟǡǻȁȃȧḁạảấầẩẫậắằẳẵặ',
  'ae': 'æǣǽ',
  'b': 'ḃḅḇ',
  'c': 'çćĉċčḉ',
  'd': 'ðďđḋḍḏḑḓ',
  'e': 'èéêëēĕėęěȅȇȩḕḗḙḛḝẹẻẽếềểễệ',
  'f': 'ḟ',
  'g': 'ĝğġģǧǵḡ',
  'h': 'ĥħȟḣḥḧḩḫẖ',
  'i': 'ìíîïĩīĭįǐȉȋḭḯỉị',
  'j': 'ĵǰ',
  'k': 'ķǩḱḳḵ',
  'l': 'ĺļľŀłḷḹḻḽ',
  'm': 'ḿṁṃ',
  'n': 'ñńņňǹṅṇṉṋ',
  'o': 'òóôõöøōŏőơǒǫǭǿȍȏȫȭȯȱṍṏṑṓọỏốồổỗộớờởỡợ',
  'oe': 'œ',
  'p': 'ṕṗ',
  'r': 'ŕŗřȑȓṙṛṝṟ',
  's': 'śŝşšſșṡṣṥṧṩẛ',
  'ss': 'ß',
  't': 'ţťțṫṭṯṱẗ',
  'u': 'ùúûüũūŭůűųưǔǖǘǚǜȕȗṳṵṷṹṻụủứừửữự',
  'v': 'ṽṿ',
  'w': 'ŵẁẃẅẇẉẘ',
  'x': 'ẋẍ',
  'y': 'ýÿŷȳẏẙỳỵỷỹ',
  'z': 'źżžẑẓẕ',
  'α': 'ά',
  'ε': 'έ',
  'η': 'ή',
  'ι': 'ίϊΐ',
  'ο': 'ό',
  'σ': 'ς',
  'υ': 'ύϋΰ',
  'ω': 'ώ',
  'г': 'ѓ',
  'е': 'ѐё',
  'и': 'ѝ',
  'к': 'ќ',
  'у': 'ў',
};

/// The Arabic alphabet with the Persian and Urdu letters in their places. A
/// group sorts as one letter: a hamza with any seat stands with alef.
const _arabic = [
  ...['اءأإؤئٱ', 'ب', 'پ', 'تة', 'ث', 'ٹ', 'ج', 'چ', 'ح', 'خ', 'د', 'ذ'],
  ...['ر', 'ز', 'ژ', 'س', 'ش', 'ص', 'ض', 'ط', 'ظ', 'ع', 'غ', 'ف', 'ڤ'],
  ...['ق', 'كک', 'گ', 'ل', 'م', 'ن', 'هہ', 'و', 'يىی'],
];

// Kinds of signs in a key, below every letter.
const _space = '\u0001', _sign = '\u0002', _number = '\u0003';

final _letters = {
  for (final MapEntry(:key, :value) in _folds.entries)
    for (final letter in value.runes) letter: key,
  for (final (place, group) in _arabic.indexed)
    for (final letter in group.runes)
      letter: String.fromCharCode(0x621 + place),
  // Read as a hamza and an alef.
  'آ'.runes.single: '\u0621\u0621',
};

/// Marks above and below letters, joiners and the stroke that stretches a
/// word. Different spellings of a word stay together without them.
final _marks = RegExp(r'[\p{M}\u0640\u200c\u200d]', unicode: true);
final _letter = RegExp(r'\p{L}', unicode: true);

/// The value of a digit in Western, Arabic or Persian form, or null.
int? digitValue(int rune) => switch (rune) {
  >= 0x30 && <= 0x39 => rune - 0x30,
  >= 0x660 && <= 0x669 => rune - 0x660,
  >= 0x6f0 && <= 0x6f9 => rune - 0x6f0,
  _ => null,
};

/// A key whose code units order [text] as a reader expects: spaces, signs,
/// numbers by value, then letters without regard to case and accents.
String sortKey(String text) {
  final key = StringBuffer(), digits = StringBuffer();
  var number = false, space = false;
  void endNumber() {
    if (!number) return;
    // The longer of two numbers without leading zeros is larger.
    final value = digits.toString();
    key
      ..write(_number)
      ..writeCharCode(value.length.clamp(0, 0xd7ff))
      ..write(value);
    digits.clear();
    number = false;
  }

  for (final rune in text.toLowerCase().replaceAll(_marks, '').runes) {
    if (digitValue(rune) case final digit?) {
      number = true;
      space = false;
      if (digit > 0 || digits.isNotEmpty) digits.write(digit);
      continue;
    }
    endNumber();
    final sign = String.fromCharCode(rune);
    if (sign.trim().isEmpty) {
      if (!space) key.write(_space);
      space = true;
      continue;
    }
    space = false;
    if (rune >= 0x61 && rune <= 0x7a) {
      key.write(sign);
    } else if (_letters[rune] case final letter?) {
      key.write(letter);
    } else {
      if (rune < 0x80 || !_letter.hasMatch(sign)) key.write(_sign);
      key.write(sign);
    }
  }
  endNumber();
  return key.toString();
}
