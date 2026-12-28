// Pure rules shared by enquiry entry, stored leads and reports.
const groups = {
  'Architect': 'A',
  'Engineer': 'A',
  'Fabricator': 'A',
  'Freelancer': 'A',
  'Builder': 'A',
  'Contractor': 'A',
  'B2B': 'B',
  'Dealer': 'B',
};
const sourceWords = {
  'Architect': r'architects?|ആർക്കിടെക്റ്റ്|ആർക്കിടെക്ട്|ആർക്കിടെക്റ്റ്‌സ്',
  'Engineer': r'engineers?|എഞ്ചിനീയർ|എൻജിനീയർ|എൻജിനിയർ',
  'Fabricator': r'fabricators?|ഫാബ്രിക്കേറ്റർ|ഫാബ്രിക്കേറ്റര്',
  'Freelancer': r'freelancers?|ഫ്രീലാൻസർ|ഫ്രീലാൻസര്',
  'Builder': r'builders?|ബിൽഡർ|ബിൽഡേഴ്സ്',
  'Contractor': r'contractors?|കോൺട്രാക്ടർ|കോൺട്രാക്ടര്',
  'B2B': r'b[ -]?(?:2|to)[ -]?b|business to business|ബി ടു ബി',
  'Dealer': r'dealers?|ഡീലർ|ഡീലര്|ഡീലർമാർ',
};
final _sources = sourceWords.map(
  (key, value) => MapEntry(
    key,
    RegExp('(?:^|[^a-z0-9])(?:$value)(?![a-z0-9])', caseSensitive: false),
  ),
);
Set<String> detectSources(String note) {
  final result = <String>{
    for (final e in _sources.entries)
      if (e.value.hasMatch(note)) e.key,
  };
  if (result.contains('Dealer')) result.remove('B2B');
  return result;
}

String? leadGroup(String source, bool business) =>
    groups[source] ?? (business ? 'B' : null);

DateTime monthLimit(DateTime start, int count) {
  final last = DateTime(start.year, start.month + count + 1, 0).day;
  return DateTime(
    start.year,
    start.month + count,
    start.day > last ? last : start.day,
  );
}

const dayCutoff = 30;
const monthCutoff = 3;
const numbers = <String, num>{
  'one': 1,
  'two': 2,
  'three': 3,
  'four': 4,
  'five': 5,
  'six': 6,
  'seven': 7,
  'eight': 8,
  'nine': 9,
  'ten': 10,
  'eleven': 11,
  'twelve': 12,
  'thirteen': 13,
  'fourteen': 14,
  'fifteen': 15,
  'twenty eight': 28,
  'thirty': 30,
  'forty five': 45,
  'forty-five': 45,
  'ഒരു': 1,
  'ഒന്ന്': 1,
  'ഒന്നര': 1.5,
  'രണ്ട്': 2,
  'രണ്ടു': 2,
  'രണ്ടര': 2.5,
  'മൂന്ന്': 3,
  'മൂന്നു': 3,
  'മൂന്നര': 3.5,
  'നാല്': 4,
  'നാലു': 4,
  'നാലര': 4.5,
  'അഞ്ച്': 5,
  'അഞ്ചു': 5,
  'ആറ്': 6,
  'ആറു': 6,
  'ഏഴ്': 7,
  'എട്ട്': 8,
  'ഒമ്പത്': 9,
  'പത്ത്': 10,
  'പതിനാല്': 14,
  'പതിനഞ്ച്': 15,
  'ഇരുപത്തെട്ട്': 28,
  'മുപ്പത്': 30,
  'നാൽപ്പത്തഞ്ച്': 45,
  'एक': 1,
  'दो': 2,
  'तीन': 3,
  'चार': 4,
  'ஒரு': 1,
  'இரண்டு': 2,
  'மூன்று': 3,
  'நான்கு': 4,
};
const _unitPattern =
    r'days?\b|weeks?\b|wks?\b|months?\b|ദിവസ|ആഴ്ച|വീക്സ്|വീക്ക്|മാസ|दिन|सप्ताह|हफ्त|महीन|நாள்|நாட்|வார|மாத';
final _span = RegExp(
  r'(?:^|[\s,;:(])([0-9]{1,4}(?:\.\d+)?|' +
      numbers.keys.join('|') +
      r')\s*(' +
      _unitPattern +
      r')',
);
DateTime? remarkDate(String input, DateTime from) {
  if (input.trim().isEmpty) return null;
  var text = input
      .toLowerCase()
      .replaceAll(RegExp(r'\s*½'), '.5')
      .replaceAll(RegExp(r'\s+1/2\s+'), '.5 ')
      .replaceAllMapped(
        RegExp(r'(ഒര|രണ്ട|മൂന്ന|നാല|അഞ്ച|ആറ|ഏഴ|എട്ട|ഒമ്പത|പത്ത)ാഴ്ച'),
        (m) => m[1] == 'ഒര' ? 'ഒരു ആഴ്ച' : '${m[1]}് ആഴ്ച',
      )
      .replaceAll('രണ്ടരയാഴ്ച', 'രണ്ടര ആഴ്ച')
      .replaceAll('ഒന്നരയാഴ്ച', 'ഒന്നര ആഴ്ച')
      .replaceAllMapped(
        RegExp(r'\b(one|two|three|four|five|six) and a half\b'),
        (m) => '${numbers[m[1]]! + .5}',
      );
  for (final zero in [0x0966, 0x0d66, 0x0be6]) {
    for (var i = 0; i < 10; i++) {
      text = text.replaceAll(String.fromCharCode(zero + i), '$i');
    }
  }
  final spans = _span.allMatches(text).toList();
  if (spans.isEmpty) return null;
  var end = 0, lastRank = 4;
  var date = DateTime(from.year, from.month, from.day);
  for (final m in spans) {
    if (end > 0 &&
        !RegExp(r'^\s*(?:and|,|\+)?\s*$')
            .hasMatch(text.substring(end, m.start)))
      return null;
    end = m.end;
    final n = num.tryParse(m[1]!) ?? numbers[m[1]]!;
    final unit = m[2]!;
    final rank = RegExp('^(month|മാസ|महीन|மாத)').hasMatch(unit)
        ? 3
        : RegExp('^(week|wk|ആഴ്ച|വീ|सप्ताह|हफ्त|வார)').hasMatch(unit)
        ? 2
        : 1;
    if (rank >= lastRank) return null;
    lastRank = rank;
    if (rank == 3) {
      if (n > 120) return null;
      date = monthLimit(from, n.floor());
      final next = monthLimit(from, n.floor() + 1);
      final days = DateTime.utc(
        next.year,
        next.month,
        next.day,
      ).difference(DateTime.utc(date.year, date.month, date.day)).inDays;
      date = DateTime(
        date.year,
        date.month,
        date.day + (days * (n % 1)).ceil(),
      );
    } else {
      final days = (n * (rank == 2 ? 7 : 1)).ceil();
      if (days > 3650) return null;
      date = DateTime(date.year, date.month, date.day + days);
    }
  }
  // For an open lower bound, show the earliest possible date.
  final prefix = text.substring(0, spans.first.start).trim();
  if (RegExp(r'\b(above|after|over|more than|later than)$').hasMatch(prefix) ||
      RegExp(
        r'^(ത്തിന് ശേഷം|ത്തിനു ശേഷം|ങ്ങൾക്കു ശേഷം|ങ്ങൾക്കുശേഷം|ം കഴിഞ്ഞ്|ം കഴിഞ്ഞാൽ|ത്തിൽ കൂടുതൽ)',
      ).hasMatch(text.substring(end))) {
    date = DateTime(date.year, date.month, date.day + 1);
  }
  return date.year > 2199 ? null : date;
}
