/// Numbers as spoken Telugu words for text-to-speech (the screen keeps digits).
/// 483000 -> "నాలుగు లక్షల ఎనభై మూడు వేలు"; as rupees "... వేల రూపాయలు".
library;

const _units = ['', 'ఒకటి', 'రెండు', 'మూడు', 'నాలుగు', 'ఐదు', 'ఆరు', 'ఏడు', 'ఎనిమిది', 'తొమ్మిది'];
const _teens = [
  'పది', 'పదకొండు', 'పన్నెండు', 'పదమూడు', 'పద్నాలుగు', 'పదిహేను', 'పదహారు', 'పదిహేడు', 'పద్దెనిమిది', 'పందొమ్మిది',
];
const _tens = ['', '', 'ఇరవై', 'ముప్పై', 'నలభై', 'యాభై', 'అరవై', 'డెబ్బై', 'ఎనభై', 'తొంభై'];

/// 1..99. [oblique]: the form used before a noun (ఒకటి -> ఒక్క).
String _below100(int n, {bool oblique = false}) {
  if (n < 10) return oblique && n == 1 ? 'ఒక్క' : _units[n];
  if (n < 20) return _teens[n - 10];
  final u = n % 10;
  return u == 0 ? _tens[n ~/ 10] : '${_tens[n ~/ 10]} ${_below100(u, oblique: oblique)}';
}

/// 1..999.
String _below1000(int n, {bool oblique = false}) {
  final h = n ~/ 100, rest = n % 100;
  if (h == 0) return _below100(rest, oblique: oblique);
  final String hw;
  if (rest == 0) {
    hw = h == 1 ? 'వంద' : '${_units[h]} ${oblique ? 'వందల' : 'వందలు'}';
    return hw;
  }
  hw = h == 1 ? 'నూట' : '${_units[h]} వందల';
  return '$hw ${_below100(rest, oblique: oblique)}';
}

/// Integer in Telugu words (Indian grouping: కోటి, లక్ష, వెయ్యి).
/// [oblique] = the whole number is followed by a noun (రూపాయలు, క్వింటాళ్ళు).
String teluguNumber(int n, {bool oblique = false}) {
  if (n == 0) return 'సున్నా';
  if (n < 0) return 'మైనస్ ${teluguNumber(-n, oblique: oblique)}';
  final parts = <String>[];
  final crore = n ~/ 10000000;
  var rest = n % 10000000;
  final lakh = rest ~/ 100000;
  rest %= 100000;
  final thousand = rest ~/ 1000;
  final below = rest % 1000;

  // each group: last group in the number keeps [oblique]; earlier groups are oblique by grammar
  bool last(int after) => after == 0;
  if (crore > 0) {
    final end = last(lakh + thousand + below);
    final word = crore == 1 ? 'కోటి' : '${teluguNumber(crore, oblique: true)} ${end && !oblique ? 'కోట్లు' : 'కోట్ల'}';
    parts.add(word);
  }
  if (lakh > 0) {
    final end = last(thousand + below);
    final word = lakh == 1
        ? (end ? 'లక్ష' : 'లక్షా')
        : '${_below100(lakh, oblique: true)} ${end && !oblique ? 'లక్షలు' : 'లక్షల'}';
    parts.add(word);
  }
  if (thousand > 0) {
    final end = last(below);
    final word = thousand == 1
        ? 'వెయ్యి'
        : '${_below100(thousand, oblique: true)} ${end && !oblique ? 'వేలు' : 'వేల'}';
    parts.add(word);
  }
  if (below > 0) parts.add(_below1000(below, oblique: oblique));
  return parts.join(' ');
}

/// "నాలుగు లక్షల ఎనభై మూడు వేల రూపాయలు"; 1 -> "ఒక్క రూపాయి".
String teluguRupees(num amount) {
  final n = amount.round().abs();
  if (n == 1) return 'ఒక్క రూపాయి';
  return '${teluguNumber(n, oblique: true)} రూపాయలు';
}

/// A decimal for speech: 2.5 -> "రెండున్నర", 12.25 -> "పన్నెండు పాయింట్ రెండు ఐదు".
String teluguDecimal(num v) {
  final whole = v.truncate();
  final frac = (v - whole).abs();
  if (frac < 1e-9) return teluguNumber(whole);
  if ((frac - 0.5).abs() < 1e-9) return whole == 0 ? 'అర' : '${teluguNumber(whole)}న్నర';
  final digits = v.toString().split('.').last;
  return '${teluguNumber(whole)} పాయింట్ ${digits.split('').map((d) => d == '0' ? 'సున్నా' : _units[int.parse(d)]).join(' ')}';
}

/// Rupee amounts from here up are spoken rounded to the nearest thousand.
const kSpeakRoundFrom = 100000;

final _varietyInText = RegExp(r'\(([^()]+?) రకం\)');
final _dateDay = RegExp(r'(\d{1,2})వ తేదీ');

/// Telugu ordinal: 1 -> ఒకటో, 4 -> నాలుగో, 20 -> ఇరవయ్యో, 21 -> ఇరవై ఒకటో.
String teluguOrdinal(int n) {
  final w = teluguNumber(n);
  if (w.endsWith('ై')) return '${w.substring(0, w.length - 1)}య్యో';
  if (w.endsWith('ు') || w.endsWith('ి')) return '${w.substring(0, w.length - 1)}ో';
  return '$wవ';
}

/// Telugu words for the English words in variety names (Agmarknet spellings).
const _varietyWords = {
  'teja': 'తేజ', 'guntur': 'గుంటూరు', 'byadgi': 'బ్యాడిగి', 'wonder': 'వండర్', 'hot': 'హాట్', 'armoor': 'ఆర్మూర్',
  'red': 'ఎర్ర', 'white': 'తెల్ల', 'new': 'కొత్త', 'old': 'పాత', 'top': 'టాప్', 'dry': 'ఎండు', 'chillies': 'మిర్చి',
  'chilli': 'మిర్చి', 'local': 'లోకల్', 'other': 'ఇతర', 'hybrid': 'హైబ్రిడ్', 'deshi': 'దేశీ', 'desi': 'దేశీ',
  'paddy': 'వరి', 'sona': 'సోనా', 'masuri': 'మసూరి', 'mahsuri': 'మసూరి', 'samba': 'సాంబ', 'swarna': 'స్వర్ణ',
  'nellore': 'నెల్లూరు', 'sanna': 'సన్న', 'sannalu': 'సన్నాలు', 'fine': 'సన్న', 'coarse': 'దొడ్డు',
  'medium': 'మధ్యస్థ', 'hansa': 'హంస', 'ratna': 'రత్న', 'shriram': 'శ్రీరామ్', 'onion': 'ఉల్లిపాయ',
  'tomato': 'టమాటా', 'cotton': 'పత్తి', 'unginned': 'గింజలతో', 'ginned': 'గింజ తీసిన', 'kapas': 'కపాస్',
  'groundnut': 'వేరుశెనగ', 'seed': 'విత్తనం', 'bold': 'బోల్డ్', 'kurnool': 'కర్నూలు', 'talu': 'తాలు',
  'molagolukulu': 'మొలగొలుకులు', 'mungari': 'ముంగారి', 'single': 'సింగిల్', 'patti': 'పట్టి', 'big': 'పెద్ద',
  'small': 'చిన్న', 'sort': 'రకం', 'first': 'మొదటి', '1st': 'మొదటి', '2nd': 'రెండో', 'with': 'తో', 'shell': 'పొట్టు',
  'hyderabad': 'హైదరాబాద్', 'madurai': 'మదురై', 'sambar': 'సాంబార్', 'farm': 'ఫార్మ్', 'gungri': 'గుంగ్రి',
  'arti': 'ఆర్తి', 'no': 'నంబర్', 'rnr': 'ఆర్ఎన్ఆర్', 'bpt': 'బీపీటీ', 'mtu': 'ఎంటీయూ', 'hmt': 'హెచ్ఎంటీ',
  'ir': 'ఐఆర్', 'mcu': 'ఎంసీయూ', 'faq': 'ఎఫ్ఏక్యూ', 'py': 'పీవై', 'rch': 'ఆర్సీహెచ్', 'lra': 'ఎల్ఆర్ఏ',
  'mech': 'మెక్', 'nasik': 'నాసిక్', 'bellary': 'బళ్లారి', 'pusa': 'పూసా', 'kadiri': 'కదిరి',
};

const _letters = {
  'a': 'ఏ', 'b': 'బీ', 'c': 'సీ', 'd': 'డీ', 'e': 'ఈ', 'f': 'ఎఫ్', 'g': 'జీ', 'h': 'హెచ్', 'i': 'ఐ', 'j': 'జే',
  'k': 'కే', 'l': 'ఎల్', 'm': 'ఎం', 'n': 'ఎన్', 'o': 'ఓ', 'p': 'పీ', 'q': 'క్యూ', 'r': 'ఆర్', 's': 'ఎస్', 't': 'టీ',
  'u': 'యూ', 'v': 'వీ', 'w': 'డబ్ల్యూ', 'x': 'ఎక్స్', 'y': 'వై', 'z': 'జెడ్',
};

/// A variety name in Telugu script for speech ("Teja" -> "తేజ", "MTU-1010" ->
/// "ఎంటీయూ 1010", "Sona Masuri (OLD)" -> "సోనా మసూరి (పాత)"); null when a word has no
/// known Telugu form (then the English name is kept).
String? teluguVariety(String v) {
  final out = StringBuffer();
  for (final m in RegExp(r'[A-Za-z0-9]+|[^A-Za-z0-9]+').allMatches(v)) {
    final t = m[0]!;
    if (!RegExp(r'[A-Za-z]').hasMatch(t)) {
      out.write(t.replaceAll(RegExp(r'[-.]'), ' '));
      continue;
    }
    final w = _varietyWords[t.toLowerCase()];
    if (w != null) {
      out.write(w);
    } else if (RegExp(r'^[A-Z]{1,4}$').hasMatch(t)) {
      out.write(t.toLowerCase().split('').map((c) => _letters[c]).join()); // an abbreviation: spell it
    } else {
      return null;
    }
  }
  return out.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

final _rupee = RegExp(r'([−-])?₹\s?(\d[\d,]*)(\.\d+)?');
final _number = RegExp(r'(?<![\w])(\d[\d,]*)(\.\d+)?(?![\w])');

/// Turns digits in a Telugu answer into words for TTS: "₹27,500" ->
/// "ఇరవై ఏడు వేల ఐదు వందల రూపాయలు", "50" -> "యాభై". English text is left alone
/// (en-IN voices read ₹ amounts fine).
String speakable(String text, String languageCode) {
  if (languageCode != 'te') return text.replaceAll('−₹', 'minus ₹');
  // variety names in Telugu script ("(Teja రకం)" -> "(తేజ రకం)"); unknown ones stay
  var s = text.replaceAllMapped(_varietyInText, (m) => '(${teluguVariety(m[1]!) ?? m[1]} రకం)');
  // "4వ తేదీ" -> "నాలుగో తేదీ"
  s = s.replaceAllMapped(_dateDay, (m) => '${teluguOrdinal(int.parse(m[1]!))} తేదీ');
  s = s.replaceAllMapped(_rupee, (m) {
    var n = int.parse(m[2]!.replaceAll(',', ''));
    // large amounts are spoken rounded (₹13,95,114 -> "సుమారు పదమూడు లక్షల తొంభై ఐదు వేల
    // రూపాయలు"); the screen keeps the exact digits
    var about = '';
    if (n >= kSpeakRoundFrom) {
      final r = (n / 1000).round() * 1000;
      if (r != n && !m.input.substring(0, m.start).trimRight().endsWith('సుమారు')) about = 'సుమారు ';
      n = r;
    }
    return '$about${m[1] != null ? 'మైనస్ ' : ''}${teluguRupees(n)}';
  });
  s = s.replaceAllMapped(_number, (m) {
    final raw = m[1]!.replaceAll(',', '');
    final v = num.parse('$raw${m[2] ?? ''}');
    return teluguDecimal(v);
  });
  return s.replaceAll('·', ',').replaceAll('–', ' నుండి ');
}
