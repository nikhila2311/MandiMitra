/// Offline fallback for the voice assistant: keyword rules for Telugu script,
/// romanised Telugu and English. Used when offline, when voice-intent fails, or
/// when the model is unsure. Pure functions (unit-tested).
library;

import 'voice_models.dart';

// ------------------------------------------------------------------ text

/// Lowercase, punctuation -> spaces, digit groups "26,500" kept together.
String normalizeText(String s) => s
    .toLowerCase()
    .replaceAll('₹', ' ₹ ')
    .replaceAllMapped(RegExp(r'(\d),(\d)'), (m) => '${m[1]}${m[2]}')
    .replaceAll(RegExp(r'[^\p{L}\p{M}\p{N}₹.\s]', unicode: true), ' ')
    .replaceAll(RegExp(r'(?<!\d)\.|\.(?!\d)'), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

List<String> tokenize(String s) => normalizeText(s).split(' ').where((t) => t.isNotEmpty).toList();

bool _startsWithAny(String token, Iterable<String> prefixes) => prefixes.any(token.startsWith);

// ------------------------------------------------------------------ crops

/// Word prefixes per crop (a token starting with one of these = that crop).
const _cropWords = <String, List<String>>{
  'red_chilli': [
    'మిర్చి', 'మిరప', 'మిరియాలు', 'mirchi', 'mirchy', 'mirapa', 'mirapakaya', 'chilli', 'chili', 'chillies',
    'chilies', 'mirch',
  ],
  'cotton': ['పత్తి', 'ప్రత్తి', 'patti', 'pathi', 'pathti', 'pratti', 'prathi', 'cotton', 'kapas'],
  'paddy': ['వడ్లు', 'వడ్ల', 'వరి', 'ధాన్యం', 'vadlu', 'vaddlu', 'vadla', 'paddy', 'dhanyam', 'rice'],
  'groundnut': [
    'వేరుశెనగ', 'వేరుశనగ', 'వేరుసెనగ', 'పల్లీ', 'verusenaga', 'verusanaga', 'verushenaga', 'groundnut',
    'ground', 'peanut', 'palli',
  ],
  'tomato': ['టమాటా', 'టమాట', 'టమోటా', 'టొమాటో', 'tomato', 'tamata', 'tamato', 'tomoto', 'tomatoes'],
  'onion': ['ఉల్లి', 'ఉల్లిపాయ', 'ఉల్లిగడ్డ', 'ullipaya', 'ullipayalu', 'ulli', 'onion', 'onions', 'ulligadda'],
};

/// Words that start like a crop word but aren't one.
const _notCrop = {'variety', 'varieties', 'vari ety', 'grounds'};

/// Exact short words (must match the whole token, not a prefix).
const _cropExact = {'vari': 'paddy', 'వరి': 'paddy'};

String? _cropOfToken(String t) {
  if (_notCrop.contains(t)) return null;
  for (final e in _cropExact.entries) {
    if (t == e.key || (t.startsWith(e.key) && t.length <= e.key.length + 3 && !t.startsWith('variet'))) {
      return e.value;
    }
  }
  for (final e in _cropWords.entries) {
    if (_startsWithAny(t, e.value)) return e.key;
  }
  return null;
}

String? parseCrop(List<String> tokens) {
  for (final t in tokens) {
    final c = _cropOfToken(t);
    if (c != null) return c;
  }
  return null;
}

// ------------------------------------------------------------------ numbers

enum _Mul { hundred, thousand, lakh }

int? _unitValue(String t) {
  const words = <String, int>{
    // Telugu script
    'ఒకటి': 1, 'ఒక': 1, 'ఒక్క': 1, 'రెండు': 2, 'మూడు': 3, 'నాలుగు': 4, 'ఐదు': 5, 'అయిదు': 5, 'ఆరు': 6,
    'ఏడు': 7, 'ఎనిమిది': 8, 'తొమ్మిది': 9, 'పది': 10, 'పదకొండు': 11, 'పన్నెండు': 12, 'పదమూడు': 13,
    'పద్నాలుగు': 14, 'పదిహేను': 15, 'పదహారు': 16, 'పదిహేడు': 17, 'పద్దెనిమిది': 18, 'పందొమ్మిది': 19,
    'ఇరవై': 20, 'ముప్పై': 30, 'ముప్పది': 30, 'నలభై': 40, 'నలబై': 40, 'యాభై': 50, 'యాబై': 50, 'ఏభై': 50,
    'అరవై': 60, 'డెబ్బై': 70, 'ఎనభై': 80, 'ఎనబై': 80, 'తొంభై': 90, 'తొంబై': 90,
    // romanised Telugu
    'okati': 1, 'oka': 1, 'okka': 1, 'rendu': 2, 'moodu': 3, 'mudu': 3, 'naalugu': 4, 'nalugu': 4, 'aidu': 5,
    'ayidu': 5, 'aaru': 6, 'aru': 6, 'edu': 7, 'yedu': 7, 'enimidi': 8, 'tommidi': 9, 'thommidi': 9, 'padi': 10,
    'pannendu': 12, 'padihenu': 15, 'iravai': 20, 'iruvai': 20, 'iravay': 20, 'muppai': 30, 'muppay': 30,
    'nalabhai': 40, 'nalabai': 40, 'nalabhay': 40, 'yabhai': 50, 'yabai': 50, 'yaabhai': 50, 'yabhay': 50,
    'ebhai': 50, 'aravai': 60, 'debbai': 70, 'enabhai': 80, 'enabai': 80, 'tombhai': 90, 'tombai': 90,
    // English
    'one': 1, 'two': 2, 'three': 3, 'four': 4, 'five': 5, 'six': 6, 'seven': 7, 'eight': 8, 'nine': 9, 'ten': 10,
    'eleven': 11, 'twelve': 12, 'fifteen': 15, 'twenty': 20, 'thirty': 30, 'forty': 40, 'fifty': 50, 'sixty': 60,
    'seventy': 70, 'eighty': 80, 'ninety': 90,
  };
  return words[t];
}

_Mul? _multiplier(String t) {
  if (_startsWithAny(t, ['వంద', 'నూట', 'నూరు', 'vanda', 'vandal', 'vandha', 'hundred'])) return _Mul.hundred;
  if (_startsWithAny(t, ['వెయ్య', 'వేయి', 'వేల', 'వేలు', 'veyyi', 'velu', 'vela', 'thousand'])) return _Mul.thousand;
  if (_startsWithAny(t, ['లక్ష', 'laksh', 'lakh', 'lac'])) return _Mul.lakh;
  return null;
}

double? _digits(String t) {
  final m = RegExp(r'^(\d+(?:\.\d+)?)(?:q|qtl|qtls|k)?$').firstMatch(t);
  if (m == null) return null;
  final v = double.parse(m[1]!);
  return t.endsWith('k') ? v * 1000 : v;
}

/// A number found in the text, with the token index after it.
class FoundNumber {
  const FoundNumber(this.value, this.start, this.end);
  final double value;
  final int start, end; // [start, end) token range
}

/// Numbers written as digits or words ("26500", "26 thousand 500", "ఇరవై ఆరు వేల ఐదు వందలు").
List<FoundNumber> findNumbers(List<String> tokens) {
  final out = <FoundNumber>[];
  var i = 0;
  while (i < tokens.length) {
    final start = i;
    double total = 0, current = 0;
    var any = false;
    while (i < tokens.length) {
      final t = tokens[i];
      final d = _digits(t) ?? _unitValue(t)?.toDouble();
      final mul = d == null ? _multiplier(t) : null;
      if (d != null) {
        // "26 500" is two numbers unless the second is smaller than the current unit place
        if (any && current > 0 && d >= 10 && current % 100 != 0 && current >= 10) break;
        if (any && current >= 1000 && d >= 1000) break;
        current += d;
        any = true;
      } else if (mul != null && (any || mul != _Mul.lakh)) {
        final base = current == 0 ? 1.0 : current;
        switch (mul) {
          case _Mul.hundred:
            current = base * 100;
          case _Mul.thousand:
            total += base * 1000;
            current = 0;
          case _Mul.lakh:
            total += base * 100000;
            current = 0;
        }
        any = true;
      } else {
        break;
      }
      i++;
    }
    if (any) {
      out.add(FoundNumber(total + current, start, i));
    } else {
      i++;
    }
  }
  return out;
}

bool _isQuintalWord(String t) => _startsWithAny(t, [
      'quintal', 'qtl', 'q', 'kvintal', 'kwintal', 'kintal', 'quntal', 'క్వింటా', 'క్వింట', 'క్వి', 'కింటా',
    ]);
bool _isTonneWord(String t) => _startsWithAny(t, ['ton', 'టన్']);
bool _isDaysWord(String t) => _startsWithAny(t, ['day', 'రోజు', 'రోజుల', 'roju', 'rojul', 'dinal']);
bool _isRupeeWord(String t) => t == '₹' || _startsWithAny(t, ['rupee', 'rs', 'రూపాయ', 'rupay', 'rupaay']);
bool _isWeekWord(String t) => _startsWithAny(t, ['week', 'వారం', 'varam', 'vaaram']);

// ------------------------------------------------------------------ intent

const _duesWords = [
  'బాకీ', 'బకాయి', 'రావాల్సిన', 'రావలసిన', 'baki', 'baaki', 'bakaayi', 'bakayi', 'dues', 'pending', 'owe',
  'owed', 'raavalsina', 'ravalsina', 'raavali', 'ravali', 'outstanding',
];
const _offerWords = [
  'ఆఫర్', 'ఇస్తున్నా', 'ఇస్తాన', 'ఇస్తామ', 'అడుగుతున్నా', 'కొంటా', 'వ్యాపారి', 'దళారి', 'offer', 'istunna',
  'isthunna', 'istanu', 'isthanu', 'istana', 'isthana', 'istamant', 'trader', 'vyapari', 'vyaapari', 'dalari',
  'buyer', 'fair', 'nyayam', 'న్యాయ', 'sarainda',
];
const _waitWords = [
  'ఆగాలా', 'ఆగమం', 'ఆగితే', 'ఆపాలా', 'ఉంచాలా', 'పెరుగుతుంద', 'తగ్గుతుంద', 'agala', 'aagala', 'aagaala',
  'aagithe', 'agithe', 'wait', 'hold', 'perugutunda', 'peruguthunda', 'perugutundaa', 'thaggutunda', 'forecast',
  'later', 'tarvata', 'tharvatha', 'తర్వాత', 'go up', 'increase', 'rise', 'పెరుగు',
];
const _whereWords = [
  'ఎక్కడ', 'ఏ మార్కెట్', 'ఏ మండి', 'లాభం', 'ekkada', 'ekkda', 'where', 'which', 'labham', 'laabham',
  'profit', 'best', 'ekkuva',
];
const _priceWords = ['ధర', 'రేటు', 'రేట్', 'dhara', 'dara', 'rate', 'price', 'dharalu', 'ధరలు', 'enta', 'entha', 'ఎంత'];
const _helpWords = [
  'help', 'సహాయం', 'సాయం', 'sahayam', 'saayam', 'ఏమి చేయ', 'em cheyagalav', 'what can you', 'how to use',
];
const _openWords = [
  'open', 'show', 'go', 'తెరువు', 'తెరవ', 'చూపించు', 'చూపు', 'teruvu', 'terava', 'chupinchu', 'choopinchu',
  'chupu', 'velli', 'వెళ్ళు',
];

const _screenWords = <VoiceScreen, List<String>>{
  VoiceScreen.compare: ['compare', 'పోల్చు', 'పోలిక', 'polchu', 'polika'],
  VoiceScreen.mandis: ['mandis', 'mandi list', 'మండీలు', 'markets', 'మార్కెట్లు'],
  VoiceScreen.pooling: ['pooling', 'pool', 'truck', 'lorry', 'ట్రక్', 'లారీ', 'shared'],
  VoiceScreen.sales: ['my sales', 'sales', 'అమ్మకాలు', 'ammakalu', 'ledger'],
  VoiceScreen.checkOffer: ['check offer', 'check an offer'],
  VoiceScreen.alerts: ['alerts', 'alert', 'notification', 'హెచ్చరిక', 'అలర్ట్'],
  VoiceScreen.settings: ['settings', 'సెట్టింగ్', 'setting'],
  VoiceScreen.home: ['home', 'హోమ్', 'హోం'],
};

/// Token [t] is the keyword [w]: a prefix match, but short words must match whole
/// ('go' is not 'Gooty').
bool _isWord(String t, String w) => w.length <= 3 ? t == w : t.startsWith(w);

bool _hasAny(String text, List<String> tokens, List<String> words) {
  for (final w in words) {
    if (w.contains(' ') ? text.contains(w) : tokens.any((t) => _isWord(t, w))) return true;
  }
  return false;
}

VoiceScreen? _screenOf(String text, List<String> tokens) {
  for (final e in _screenWords.entries) {
    if (_hasAny(text, tokens, e.value)) return e.key;
  }
  return null;
}

VoiceIntent _intentOf(String text, List<String> tokens) {
  if (_hasAny(text, tokens, _duesWords)) return VoiceIntent.myDues;
  if (_hasAny(text, tokens, _offerWords)) return VoiceIntent.checkOffer;
  if (_hasAny(text, tokens, _waitWords)) return VoiceIntent.sellOrWait;
  if (_hasAny(text, tokens, _openWords) && _screenOf(text, tokens) != null) return VoiceIntent.openScreen;
  if (_hasAny(text, tokens, _whereWords)) return VoiceIntent.whereToSell;
  if (_hasAny(text, tokens, _priceWords)) return VoiceIntent.priceAtMandi;
  if (_hasAny(text, tokens, _helpWords)) return VoiceIntent.help;
  return VoiceIntent.unknown;
}

// ------------------------------------------------------------------ mandi names

const _te = <String, String>{
  'అ': 'a', 'ఆ': 'aa', 'ఇ': 'i', 'ఈ': 'ii', 'ఉ': 'u', 'ఊ': 'uu', 'ఋ': 'ru', 'ఎ': 'e', 'ఏ': 'ee', 'ఐ': 'ai',
  'ఒ': 'o', 'ఓ': 'oo', 'ఔ': 'au',
};
const _teCons = <String, String>{
  'క': 'k', 'ఖ': 'kh', 'గ': 'g', 'ఘ': 'gh', 'ఙ': 'n', 'చ': 'ch', 'ఛ': 'chh', 'జ': 'j', 'ఝ': 'jh', 'ఞ': 'n',
  'ట': 't', 'ఠ': 'th', 'డ': 'd', 'ఢ': 'dh', 'ణ': 'n', 'త': 't', 'థ': 'th', 'ద': 'd', 'ధ': 'dh', 'న': 'n',
  'ప': 'p', 'ఫ': 'ph', 'బ': 'b', 'భ': 'bh', 'మ': 'm', 'య': 'y', 'ర': 'r', 'ఱ': 'r', 'ల': 'l', 'ళ': 'l',
  'వ': 'v', 'శ': 'sh', 'ష': 'sh', 'స': 's', 'హ': 'h',
};
const _teSigns = <String, String>{
  'ా': 'aa', 'ి': 'i', 'ీ': 'ii', 'ు': 'u', 'ూ': 'uu', 'ృ': 'ru', 'ె': 'e', 'ే': 'ee', 'ై': 'ai', 'ొ': 'o',
  'ో': 'oo', 'ౌ': 'au',
};

/// Rough Telugu script -> Latin (enough to match mandi names).
String transliterate(String s) {
  final b = StringBuffer();
  final chars = s.split('');
  for (var i = 0; i < chars.length; i++) {
    final c = chars[i];
    final cons = _teCons[c];
    if (cons != null) {
      b.write(cons);
      final next = i + 1 < chars.length ? chars[i + 1] : '';
      if (next == '్') {
        i++;
      } else if (_teSigns.containsKey(next)) {
        b.write(_teSigns[next]);
        i++;
      } else {
        b.write('a');
      }
    } else if (_te.containsKey(c)) {
      b.write(_te[c]);
    } else if (c == 'ం') {
      b.write('m');
    } else if (c == 'ః') {
      b.write('h');
    } else {
      b.write(c);
    }
  }
  return b.toString();
}

/// Phonetic key so spelling variants meet: "Guntur" / "గుంటూరు" -> "guntur",
/// "Kurnool" -> "kurnul", "Warangal" / "వరంగల్" -> "varangal".
String phoneticKey(String s) {
  var k = transliterate(s.toLowerCase()).replaceAll(RegExp(r'[^a-z]'), '');
  const pairs = [
    ('aa', 'a'), ('ee', 'i'), ('ii', 'i'), ('oo', 'u'), ('uu', 'u'), ('ou', 'u'), ('w', 'v'), ('th', 't'),
    ('dh', 'd'), ('bh', 'b'), ('ph', 'p'), ('kh', 'k'), ('gh', 'g'), ('sh', 's'), ('ch', 'c'), ('z', 'j'),
    ('q', 'k'), ('ck', 'k'), ('x', 'ks'), ('y', 'i'),
  ];
  for (final (a, b) in pairs) {
    k = k.replaceAll(a, b);
  }
  k = k.replaceAll(RegExp(r'(.)\1+'), r'$1');
  k = k.replaceAllMapped(RegExp(r'(.)\1+'), (m) => m[1]!);
  k = k.replaceAllMapped(RegExp(r'm(?=[tdkgcjn])'), (_) => 'n');
  k = k.replaceAll(RegExp(r'[au]+$'), '');
  return k;
}

const _caseEndingsTe = ['లోని', 'లోనే', 'లో', 'కి', 'కు', 'నుంచి', 'నుండి', 'దగ్గర', 'మార్కెట్', 'మండి'];
const _caseEndingsEn = ['loni', 'lone', 'lo', 'ki', 'ku', 'nunchi', 'ninchi', 'nundi', 'daggara'];

Iterable<String> _variants(String token) sync* {
  yield token;
  for (final e in [..._caseEndingsTe, ..._caseEndingsEn]) {
    if (token.endsWith(e) && token.length - e.length >= 3) yield token.substring(0, token.length - e.length);
  }
}

int levenshtein(String a, String b) {
  if (a == b) return 0;
  if (a.isEmpty) return b.length;
  if (b.isEmpty) return a.length;
  var prev = List<int>.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final cur = List<int>.filled(b.length + 1, 0)..[0] = i;
    for (var j = 1; j <= b.length; j++) {
      final cost = a[i - 1] == b[j - 1] ? 0 : 1;
      cur[j] = [prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + cost].reduce((x, y) => x < y ? x : y);
    }
    prev = cur;
  }
  return prev[b.length];
}

int _allowed(int len) => len >= 7 ? 2 : (len >= 4 ? 1 : 0);

/// Words never taken as a mandi name.
bool _isKeywordToken(String t) =>
    _cropOfToken(t) != null ||
    _unitValue(t) != null ||
    _multiplier(t) != null ||
    _digits(t) != null ||
    _isQuintalWord(t) ||
    [..._duesWords, ..._offerWords, ..._waitWords, ..._whereWords, ..._priceWords, ..._openWords]
        .any((w) => !w.contains(' ') && _isWord(t, w));

/// The mandi from [names] that a word in [text] sounds like (null = none close enough).
String? matchMandi(String text, Iterable<String> names) {
  final tokens = tokenize(text).where((t) => t.length >= 3 && !_isKeywordToken(t)).toList();
  if (tokens.isEmpty) return null;
  final keys = <String, List<String>>{};
  for (final n in names) {
    final words = n.split(RegExp(r'[\s(),/-]+')).where((w) => w.length >= 3).toList();
    keys[n] = {
      phoneticKey(n),
      if (words.isNotEmpty) phoneticKey(words.first),
    }.where((k) => k.length >= 3).toList();
  }
  String? best;
  var bestScore = 1 << 30;
  final spans = [
    for (var i = 0; i < tokens.length; i++) ...[
      tokens[i],
      if (i + 1 < tokens.length) '${tokens[i]}${tokens[i + 1]}',
    ],
  ];
  for (final span in spans) {
    for (final v in _variants(span)) {
      final k = phoneticKey(v);
      if (k.length < 3) continue;
      for (final e in keys.entries) {
        for (final nk in e.value) {
          final d = levenshtein(k, nk);
          if (d > _allowed(nk.length)) continue;
          // prefer exact, then the full name over its first word
          final score = d * 10 + (nk == e.value.first ? 0 : 1);
          if (score < bestScore) {
            bestScore = score;
            best = e.key;
          }
        }
      }
    }
  }
  return best;
}

/// The words of [text] that could be a mandi name (for display / the server-less path).
String? _mandiWords(List<String> tokens) {
  for (var i = 0; i < tokens.length; i++) {
    for (final v in _variants(tokens[i])) {
      if (v != tokens[i] && !_isKeywordToken(v) && v.length >= 3) return v;
    }
  }
  return null;
}

// ------------------------------------------------------------------ parse

/// Understands [text] without the network. [mandiNames]: the cached mandi list
/// (English names); when given, a matched mandi is returned with its proper name.
VoiceQuery parseLocally(String text, {Iterable<String> mandiNames = const []}) {
  final norm = normalizeText(text);
  final tokens = norm.split(' ').where((t) => t.isNotEmpty).toList();
  final intent = _intentOf(norm, tokens);
  final crop = parseCrop(tokens);

  double? quantity, offer;
  int? days;
  final numbers = findNumbers(tokens);
  final used = <FoundNumber>{};
  for (final n in numbers) {
    final next = n.end < tokens.length ? tokens[n.end] : '';
    final prev = n.start > 0 ? tokens[n.start - 1] : '';
    if (_isQuintalWord(next) && n.value > 0 && n.value <= 9999) {
      quantity ??= n.value;
      used.add(n);
    } else if (_isTonneWord(next) && n.value > 0 && n.value <= 999) {
      quantity ??= n.value * 10;
      used.add(n);
    } else if (_isDaysWord(next)) {
      days ??= n.value.round();
      used.add(n);
    } else if (_isRupeeWord(next) || _isRupeeWord(prev)) {
      offer ??= n.value;
      used.add(n);
    }
  }
  // A bare number is never a quantity ("oka lorry load" is not 1 quintal): only a
  // number followed by quintal/tonne counts. In an offer question a bare number
  // >= 500 is the offered price per quintal.
  final free = numbers.where((n) => !used.contains(n)).toList();
  if (intent == VoiceIntent.checkOffer) {
    offer ??= free.where((n) => n.value >= 500).firstOrNull?.value;
  }
  if (days == null && tokens.any(_isWeekWord)) days = 7;
  if (days != null && !kVoiceHorizons.contains(days)) {
    // nearest horizon we forecast
    days = kVoiceHorizons.reduce((a, b) => (a - days!).abs() <= (b - days).abs() ? a : b);
  }
  if (offer != null && (offer < 100 || offer > 200000)) offer = null;

  final names = mandiNames.toList();
  final mandi = names.isEmpty ? _mandiWords(tokens) : matchMandi(norm, names);

  return VoiceQuery(
    intent: intent,
    crop: crop,
    quantityQ: quantity,
    mandi: mandi,
    offerPrice: offer,
    horizonDays: days,
    screen: intent == VoiceIntent.openScreen ? _screenOf(norm, tokens) : null,
    confidence: intent == VoiceIntent.unknown ? 0 : 0.7,
    source: VoiceSource.local,
  );
}

/// Reads only the missing slots from a follow-up answer ("50", "మిర్చి", "26500").
VoiceQuery parseFollowUp(String text, VoiceQuery base, {Iterable<String> mandiNames = const []}) {
  final p = parseLocally(text, mandiNames: mandiNames);
  final nums = [for (final n in findNumbers(tokenize(text))) if (n.value > 0) n.value];
  var q = p.quantityQ, offer = p.offerPrice;
  for (final v in nums) {
    if (v == q || v == offer) continue;
    if (base.intent == VoiceIntent.checkOffer && base.offerPrice == null && offer == null && v >= 100) {
      offer = v;
    } else if (base.quantityQ == null && q == null && v <= 9999) {
      q = v;
    }
  }
  return base.fillFrom(VoiceQuery(
    crop: p.crop,
    quantityQ: q,
    offerPrice: offer,
    mandi: p.mandi,
    horizonDays: p.horizonDays,
  ));
}

/// True when the local result can be answered at once, without asking the
/// server: a clear intent plus the slots that intent needs (the crop may come
/// from a one-crop profile).
bool isConfidentLocally(VoiceQuery q, List<String> profileCrops) {
  final hasCrop = q.crop != null || profileCrops.length == 1;
  return switch (q.intent) {
    VoiceIntent.whereToSell => hasCrop && q.quantityQ != null,
    VoiceIntent.priceAtMandi || VoiceIntent.sellOrWait => hasCrop,
    VoiceIntent.checkOffer => hasCrop && q.offerPrice != null,
    VoiceIntent.myDues || VoiceIntent.help => true,
    VoiceIntent.openScreen => q.screen != null,
    VoiceIntent.unknown => false,
  };
}

// ------------------------------------------------------------------ units & language

/// The text names a quantity unit (quintal / tonne), so a number in it may be a quantity.
bool hasQuantityUnit(String text) => tokenize(text).any((t) =>
    RegExp(r'^\d+(\.\d+)?(q|qtl|qtls)$').hasMatch(t) ||
    const {'q', 'qtl', 'qtls'}.contains(t) ||
    _startsWithAny(t, [
      'quintal', 'kvintal', 'kwintal', 'kintal', 'quntal', 'క్వింటా', 'క్వింట', 'కింటా', 'ton', 'టన్',
    ]));

/// "a lorry/tractor load": a load, not a number of quintals (the assistant asks).
bool mentionsLoad(String text) {
  final t = tokenize(text);
  final vehicle = t.any((w) => _startsWithAny(w, ['lorry', 'tractor', 'truck', 'లారీ', 'ట్రాక్టర్', 'ట్రక్']));
  final load = t.any((w) => _startsWithAny(w, ['load', 'lod', 'లోడ్', 'బండి']));
  return vehicle && load;
}

final _teluguScript = RegExp(r'[ఀ-౿]');

bool containsTelugu(String s) => _teluguScript.hasMatch(s);

/// Romanised Telugu words farmers use (whole tokens).
const _teWords = {
  'naa', 'naaku', 'naku', 'nenu', 'maa', 'maaku', 'daggara', 'dagara', 'ekkada', 'ekkda', 'ekkuva', 'takkuva',
  'enta', 'entha', 'undi', 'unnayi', 'unnai', 'unnadi', 'emi', 'emiti', 'enti', 'cheppu', 'cheppandi', 'ivvali',
  'raavali', 'ravali', 'baki', 'baaki', 'agala', 'aagala', 'aagaala', 'dhara', 'dharalu', 'labham', 'laabham',
  'ledu', 'kada', 'ela', 'eppudu', 'lo', 'ki', 'ku', 'nunchi', 'mirchi', 'vadlu', 'patti', 'ullipaya',
  'verusenaga', 'teruvu', 'chupinchu', 'rojulu', 'vyapari', 'ammali', 'ammala', 'ammithe', 'ammite', 'amma',
  'vastundi', 'vasthundi', 'istunnaru', 'isthunnaru', 'istaru', 'kavali', 'chala', 'inka', 'ippudu',
};

/// English words that mark an English sentence.
const _enWords = {
  'the', 'is', 'are', 'what', 'where', 'should', 'i', 'my', 'for', 'how', 'much', 'many', 'sell', 'price',
  'of', 'to', 'at', 'in', 'me', 'do', 'does', 'will', 'today', 'which', 'best', 'offer', 'offering', 'trader',
  'wait', 'dues', 'owe', 'open', 'show', 'help', 'can', 'you', 'a', 'an', 'and', 'have', 'has', 'get', 'go',
  'up', 'money', 'pending', 'market', 'please',
};

/// Language of the question: 'te' (Telugu script, or romanised Telugu words),
/// 'en' (clear English), or null (can't tell, e.g. "help 50").
String? detectLanguage(String text) {
  if (containsTelugu(text)) return 'te';
  final tokens = tokenize(text);
  final te = tokens.where((t) => _teWords.contains(t) || _startsWithAny(t, ['ammi', 'ekkad', 'vastun', 'istun', 'isthun', 'raaval'])).length;
  final en = tokens.where(_enWords.contains).length;
  if (te > 0 && te >= en) return 'te';
  if (en > 0) return 'en';
  return null;
}
