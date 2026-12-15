import 'package:flutter_test/flutter_test.dart';
import 'package:mandimitra/features/voice/telugu_numbers.dart';

void main() {
  test('cardinal numbers', () {
    expect(teluguNumber(483000), 'నాలుగు లక్షల ఎనభై మూడు వేలు');
    expect(teluguNumber(27500), 'ఇరవై ఏడు వేల ఐదు వందలు');
    expect(teluguNumber(2441), 'రెండు వేల నాలుగు వందల నలభై ఒకటి');
    expect(teluguNumber(50), 'యాభై');
    expect(teluguNumber(35), 'ముప్పై ఐదు');
    expect(teluguNumber(100), 'వంద');
    expect(teluguNumber(101), 'నూట ఒకటి');
    expect(teluguNumber(1000), 'వెయ్యి');
    expect(teluguNumber(1500), 'వెయ్యి ఐదు వందలు');
    expect(teluguNumber(100000), 'లక్ష');
    expect(teluguNumber(120000), 'లక్షా ఇరవై వేలు');
    expect(teluguNumber(15), 'పదిహేను');
    expect(teluguNumber(0), 'సున్నా');
    expect(teluguNumber(12500000), 'కోటి ఇరవై ఐదు లక్షలు');
  });

  test('rupees (oblique form before రూపాయలు)', () {
    expect(teluguRupees(483000), 'నాలుగు లక్షల ఎనభై మూడు వేల రూపాయలు');
    expect(teluguRupees(27500), 'ఇరవై ఏడు వేల ఐదు వందల రూపాయలు');
    expect(teluguRupees(2441), 'రెండు వేల నాలుగు వందల నలభై ఒక్క రూపాయలు');
    expect(teluguRupees(1), 'ఒక్క రూపాయి');
    expect(teluguRupees(-34000), 'ముప్పై నాలుగు వేల రూపాయలు');
  });

  test('decimals', () {
    expect(teluguDecimal(2.5), 'రెండున్నర');
    expect(teluguDecimal(0.5), 'అర');
    expect(teluguDecimal(50), 'యాభై');
  });

  test('speakable: digits on screen -> words for Telugu TTS; English untouched', () {
    expect(speakable('గుంటూరు: ₹4,83,000 వస్తుంది', 'te'), 'గుంటూరు: నాలుగు లక్షల ఎనభై మూడు వేల రూపాయలు వస్తుంది');
    expect(speakable('50 క్వింటాళ్ళు', 'te'), 'యాభై క్వింటాళ్ళు');
    expect(speakable('−₹1,200', 'te'), 'మైనస్ వెయ్యి రెండు వందల రూపాయలు');
    expect(speakable('Guntur: ₹4,83,000', 'en'), 'Guntur: ₹4,83,000');
    expect(speakable('BPT 5204', 'te'), 'BPT ఐదు వేల రెండు వందల నాలుగు');
  });

  test('large amounts spoken rounded, exact on screen', () {
    expect(speakable('సుమారు ₹13,95,114 చేతికి', 'te'), 'సుమారు పదమూడు లక్షల తొంభై ఐదు వేల రూపాయలు చేతికి');
    expect(speakable('మొత్తం ₹4,83,400', 'te'), 'మొత్తం సుమారు నాలుగు లక్షల ఎనభై మూడు వేల రూపాయలు');
    expect(speakable('₹4,83,000', 'te'), 'నాలుగు లక్షల ఎనభై మూడు వేల రూపాయలు', reason: 'already round');
    expect(speakable('₹71,834', 'te'), 'డెబ్బై ఒక్క వేల ఎనిమిది వందల ముప్పై నాలుగు రూపాయలు', reason: 'under a lakh: exact');
  });

  test('variety names in Telugu script for speech', () {
    expect(teluguVariety('Teja'), 'తేజ');
    expect(teluguVariety('MTU-1010'), 'ఎంటీయూ 1010');
    expect(teluguVariety('Sona Masuri (OLD)'), 'సోనా మసూరి (పాత)');
    expect(teluguVariety('BPT'), 'బీపీటీ');
    expect(teluguVariety('Wonder Hot'), 'వండర్ హాట్');
    expect(teluguVariety('Xyzzyplant'), isNull);
    expect(speakable('ఎండు మిర్చి (Teja రకం) ధర', 'te'), 'ఎండు మిర్చి (తేజ రకం) ధర');
    expect(speakable('వరి (MTU-1010 రకం)', 'te'), 'వరి (ఎంటీయూ వెయ్యి పది రకం)');
    expect(speakable('(Xyzzyplant రకం)', 'te'), '(Xyzzyplant రకం)', reason: 'no Telugu form: English kept');
  });

  test('dates and ordinals', () {
    expect(teluguOrdinal(1), 'ఒకటో');
    expect(teluguOrdinal(4), 'నాలుగో');
    expect(teluguOrdinal(20), 'ఇరవయ్యో');
    expect(teluguOrdinal(21), 'ఇరవై ఒకటో');
    expect(speakable('4వ తేదీ ధర', 'te'), 'నాలుగో తేదీ ధర');
  });
}
