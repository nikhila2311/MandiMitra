import 'package:flutter_test/flutter_test.dart';
import 'package:mandimitra/features/voice/local_parser.dart';
import 'package:mandimitra/features/voice/voice_models.dart';

const mandis = [
  'Guntur', 'Warangal', 'Kurnool', 'Khammam', 'Nizamabad', 'Duggirala', 'Gooty', 'Vijayawada', 'Tenali',
  'Hyderabad (Bowenpally)',
];

/// One phrase and what must come out. Slots not listed must be null.
class Case {
  const Case(this.text, this.intent, {this.crop, this.q, this.mandi, this.offer, this.days, this.screen});
  final String text;
  final VoiceIntent intent;
  final String? crop, mandi;
  final double? q, offer;
  final int? days;
  final VoiceScreen? screen;

  List<String> diff(VoiceQuery r) => [
        if (r.intent != intent) 'intent ${r.intent.wire} != ${intent.wire}',
        if (r.crop != crop) 'crop ${r.crop} != $crop',
        if (r.quantityQ != q) 'q ${r.quantityQ} != $q',
        if (r.mandi != mandi) 'mandi ${r.mandi} != $mandi',
        if (r.offerPrice != offer) 'offer ${r.offerPrice} != $offer',
        if (r.horizonDays != days) 'days ${r.horizonDays} != $days',
        if (r.screen != screen) 'screen ${r.screen} != $screen',
      ];
}

const W = VoiceIntent.whereToSell, P = VoiceIntent.priceAtMandi, O = VoiceIntent.checkOffer,
    S = VoiceIntent.sellOrWait, D = VoiceIntent.myDues, X = VoiceIntent.openScreen, H = VoiceIntent.help;

const cases = [
  // romanised Telugu
  Case('Naa daggara 50 quintals mirchi undi. Ekkada ammithe ekkuva labham vastundi?', W, crop: 'red_chilli', q: 50),
  Case('naku enta baki raavali', D),
  Case('Warangal lo patti rate entha', P, crop: 'cotton', mandi: 'Warangal'),
  Case('vyapari quintal ki 7000 istunnaru verusenaga ki, sarainda?', O, crop: 'groundnut', offer: 7000),
  Case('tomato ammala 3 rojulu agala', S, crop: 'tomato', days: 3),
  Case('pooling teruvu', X, screen: VoiceScreen.pooling),
  Case('Vijayawada lo ullipaya dhara', P, crop: 'onion', mandi: 'Vijayawada'),
  // Telugu script
  Case('గుంటూరులో మిర్చి ధర ఎంత?', P, crop: 'red_chilli', mandi: 'Guntur'),
  Case('వడ్లు అమ్మాలా ఆగాలా?', S, crop: 'paddy'),
  Case('నా దగ్గర యాభై క్వింటాళ్ళ పత్తి ఉంది, ఎక్కడ అమ్మితే లాభం?', W, crop: 'cotton', q: 50),
  Case('కర్నూలులో ఉల్లిపాయ ధర', P, crop: 'onion', mandi: 'Kurnool'),
  Case('ఖమ్మంలో మిర్చికి ఇరవై ఆరు వేల ఐదు వందలు ఇస్తున్నారు', O, crop: 'red_chilli', mandi: 'Khammam', offer: 26500),
  Case('ముప్పై క్వింటాళ్ళ వడ్లు ఎక్కడ అమ్మాలి', W, crop: 'paddy', q: 30),
  Case('నాకు ఎంత బాకీ రావాలి?', D),
  Case('ఏమి చేయగలవు?', H),
  // English
  Case('Trader is offering 26500 for my chilli at Guntur', O, crop: 'red_chilli', mandi: 'Guntur', offer: 26500),
  Case('Where should I sell 40 quintals of cotton?', W, crop: 'cotton', q: 40),
  Case("What is today's onion price in Kurnool?", P, crop: 'onion', mandi: 'Kurnool'),
  Case('Should I wait a week to sell my tomatoes?', S, crop: 'tomato', days: 7),
  Case('How much money do traders still owe me?', D),
  Case('Open my sales', X, screen: VoiceScreen.sales),
  Case('help', H),
  // mixed
  Case('Trader offering 2400 per quintal for paddy, I have 100 quintals', O, crop: 'paddy', q: 100, offer: 2400),
  Case('Guntur market lo mirchi price will go up?', S, crop: 'red_chilli', mandi: 'Guntur'),
];

void main() {
  test('fallback parser: >= 16 of ${cases.length} phrases fully right (intent + every slot)', () {
    final failures = <String>[];
    for (final c in cases) {
      final d = c.diff(parseLocally(c.text, mandiNames: mandis));
      if (d.isNotEmpty) failures.add('"${c.text}": ${d.join('; ')}');
    }
    final ok = cases.length - failures.length;
    // ignore: avoid_print
    print('Fallback parser accuracy: $ok/${cases.length}${failures.isEmpty ? '' : '\n  ${failures.join('\n  ')}'}');
    expect(cases.length, greaterThanOrEqualTo(20));
    expect(ok, greaterThanOrEqualTo(16), reason: failures.join('\n'));
  });

  test('unclear speech -> unknown with confidence 0 (assistant asks again)', () {
    final r = parseLocally('hmm ok blah', mandiNames: mandis);
    expect(r.intent, VoiceIntent.unknown);
    expect(r.confidence, 0);
  });

  group('numbers', () {
    double? first(String s) {
      final n = findNumbers(tokenize(s));
      return n.isEmpty ? null : n.first.value;
    }

    test('digits, commas, words', () {
      expect(first('26,500'), 26500);
      expect(first('26 thousand 500'), 26500);
      expect(first('twenty five'), 25);
      expect(first('యాభై'), 50);
      expect(first('ముప్పై ఐదు'), 35);
      expect(first('వంద'), 100);
      expect(first('రెండు వందలు'), 200);
      expect(first('ఇరవై ఏడు వేల ఐదు వందలు'), 27500);
      expect(first('ఒక లక్ష'), 100000);
      expect(first('yabhai'), 50);
      expect(first('2.5 q'), 2.5);
    });

    test('two numbers next to each other stay apart', () {
      final n = findNumbers(tokenize('50 26500'));
      expect(n.map((x) => x.value), [50, 26500]);
    });

    test('tonnes -> quintals', () {
      expect(parseLocally('5 tonnes cotton ekkada ammali').quantityQ, 50);
    });
  });

  group('mandi matching', () {
    test('spelling variants and Telugu case endings', () {
      expect(matchMandi('gunturlo', mandis), 'Guntur');
      expect(matchMandi('Karnool', mandis), 'Kurnool');
      expect(matchMandi('వరంగల్ మార్కెట్', mandis), 'Warangal');
      expect(matchMandi('nizamabadu', mandis), 'Nizamabad');
      expect(matchMandi('Hyderabad', mandis), 'Hyderabad (Bowenpally)');
      expect(matchMandi('Gooty lo', mandis), 'Gooty');
    });

    test('no false match on ordinary words', () {
      expect(matchMandi('mirchi rate entha', mandis), isNull);
      expect(matchMandi('where to sell 50 quintals', mandis), isNull);
    });

    test('phonetic keys', () {
      expect(phoneticKey('గుంటూరు'), 'guntur');
      expect(phoneticKey('Guntur'), 'guntur');
      expect(phoneticKey('వరంగల్'), phoneticKey('Warangal'));
    });
  });

  test('isConfidentLocally: intent + the slots it needs', () {
    VoiceQuery p(String s) => parseLocally(s, mandiNames: mandis);
    const two = ['red_chilli', 'cotton'];
    expect(isConfidentLocally(p('Where should I sell 40 quintals of cotton?'), two), isTrue);
    expect(isConfidentLocally(p('where to sell chilli'), two), isFalse, reason: 'no quantity');
    expect(isConfidentLocally(p('where to sell 50 quintals'), two), isFalse, reason: 'no crop, two profile crops');
    expect(isConfidentLocally(p('where to sell 50 quintals'), const ['paddy']), isTrue, reason: 'one profile crop');
    expect(isConfidentLocally(p('గుంటూరులో మిర్చి ధర ఎంత?'), two), isTrue);
    expect(isConfidentLocally(p('Trader is offering 26500 for my chilli at Guntur'), two), isTrue);
    expect(isConfidentLocally(p('trader is offering for chilli'), two), isFalse, reason: 'no offer price');
    expect(isConfidentLocally(p('naku enta baki raavali'), two), isTrue);
    expect(isConfidentLocally(p('Open my sales'), two), isTrue);
    expect(isConfidentLocally(p('hmm ok'), two), isFalse);
  });

  group('follow-up answers fill only the missing slot', () {
    test('quantity', () {
      const base = VoiceQuery(intent: VoiceIntent.whereToSell, crop: 'red_chilli');
      expect(parseFollowUp('50', base).quantityQ, 50);
      expect(parseFollowUp('యాభై క్వింటాళ్ళు', base).quantityQ, 50);
      expect(parseFollowUp('50', base).crop, 'red_chilli');
    });
    test('crop', () {
      const base = VoiceQuery(intent: VoiceIntent.whereToSell, quantityQ: 50);
      final r = parseFollowUp('పత్తి', base);
      expect(r.crop, 'cotton');
      expect(r.quantityQ, 50);
    });
    test('offer price', () {
      const base = VoiceQuery(intent: VoiceIntent.checkOffer, crop: 'red_chilli');
      expect(parseFollowUp('26500', base).offerPrice, 26500);
      expect(parseFollowUp('ఇరవై ఆరు వేలు', base).offerPrice, 26000);
    });
  });

  group('answer language of the question', () {
    for (final (text, lang) in const [
      ('గుంటూరులో మిర్చి ధర ఎంత?', 'te'),
      ('Naa daggara 50 quintals mirchi undi. Ekkada ammithe ekkuva labham vastundi?', 'te'),
      ('mirchi ekkada ammali', 'te'),
      ('naku enta baki raavali', 'te'),
      ('Guntur lo mirchi rate entha', 'te'),
      ('Trader is offering 26500 for my chilli at Guntur', 'en'),
      ('Should I wait a week to sell my tomatoes?', 'en'),
      ('What is the chilli price at Guntur?', 'en'),
      ('open pooling', 'en'),
    ]) {
      test(text, () => expect(detectLanguage(text), lang));
    }
    test('cannot tell', () => expect(detectLanguage('50'), isNull));
  });

  group('a bare number is not a quantity', () {
    test('"oka lorry load" -> no quantity (assistant asks)', () {
      final q = parseLocally('oka lorry load mirchi ekkada ammali');
      expect(q.intent, VoiceIntent.whereToSell);
      expect(q.crop, 'red_chilli');
      expect(q.quantityQ, isNull);
      expect(mentionsLoad('oka lorry load mirchi'), isTrue);
      expect(mentionsLoad('ట్రాక్టర్ లోడ్ వడ్లు'), isTrue);
    });
    test('"mirchi 50 ekkada" -> no quantity; "50 quintal" -> 50', () {
      expect(parseLocally('mirchi 50 ekkada ammali').quantityQ, isNull);
      expect(parseLocally('mirchi 50 quintal ekkada ammali').quantityQ, 50);
      expect(parseLocally('50 క్వింటాళ్ళ మిర్చి ఎక్కడ అమ్మాలి').quantityQ, 50);
    });
    test('units', () {
      expect(hasQuantityUnit('50 quintals'), isTrue);
      expect(hasQuantityUnit('50q mirchi'), isTrue);
      expect(hasQuantityUnit('50 క్వింటాళ్ళు'), isTrue);
      expect(hasQuantityUnit('oka lorry load'), isFalse);
    });
    test('offer: the bare big number is still the offered price', () {
      final q = parseLocally('Trader is offering 26500 for my chilli at Guntur', mandiNames: const ['Guntur']);
      expect(q.offerPrice, 26500);
      expect(q.quantityQ, isNull);
    });
  });
}
