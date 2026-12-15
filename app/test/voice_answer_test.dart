import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Locale;
import 'package:mandimitra/features/compare/compare_logic.dart';
import 'package:mandimitra/features/forecast/forecast_logic.dart';
import 'package:mandimitra/features/prices/price_logic.dart';
import 'package:mandimitra/features/prices/price_models.dart';
import 'package:mandimitra/features/sales/sale.dart';
import 'package:mandimitra/features/voice/voice_answer.dart';
import 'package:mandimitra/features/voice/voice_models.dart';
import 'package:mandimitra/l10n/app_localizations.dart';

import 'helpers.dart' show forecastRow, priceRow, testVehicles;

final kNow = DateTime(2026, 12, 8, 10);
final en = lookupAppLocalizations(const Locale('en'));
final te = lookupAppLocalizations(const Locale('te'));

Candidate cand(int id, String name, double price, double km) => Candidate(
      mandiId: id, mandiName: name, district: name, variety: 'Teja', arrivalDate: DateTime(2026, 12, 7),
      modalPrice: price, minPrice: price - 900, maxPrice: price + 600, straightKm: km, roadKm: km * 1.2,
      roadMinutes: km * 2, daysOld: 1,
    );

/// Distinctive numbers so any number in an answer can be traced back to this data.
final candidates = [cand(1, 'Guntur', 27413, 12), cand(2, 'Warangal', 29177, 260), cand(3, 'Khammam', 28051, 190)];
const costs = CostSettings(commissionPct: 2, marketFeePct: 1, hamaliPerQ: 17, weighingPerQ: 3, miscPerQ: 5);
final transport = OwnVehicle(testVehicles.last);

class FakeData implements VoiceData {
  FakeData({this.crops = const ['red_chilli', 'cotton']});
  List<String> crops;
  CompareProblem? problem;
  Map<int, String> teNames = const {};
  List<Sale> salesRows = const [];
  List<PriceRow> rows = [
    priceRow(mandiId: 1, mandi: 'Guntur', variety: 'Teja', date: DateTime(2026, 12, 7), modal: 27413, min: 26511, km: 12),
    priceRow(mandiId: 2, mandi: 'Warangal', variety: 'Teja', date: DateTime(2026, 12, 8), modal: 29177, min: 28000, km: 260),
  ];
  ForecastBundle bundle = const ForecastBundle(rows: []);
  final calls = <String>[];

  @override
  DateTime now() => kNow;
  @override
  List<String> get profileCrops => crops;
  @override
  Future<List<VoiceMandi>> mandis() async =>
      [for (final (id, n) in const [(1, 'Guntur'), (2, 'Warangal'), (3, 'Khammam')]) VoiceMandi(id, n, nameTe: teNames[id])];
  @override
  Future<List<String>> varieties(String crop) async => ['Teja', '334'];
  @override
  Future<String?> defaultVariety(String crop) async => 'Teja';
  @override
  Future<VoiceCompare> compare({required String crop, required String? variety, required double quantityQ}) async {
    calls.add('compare $crop $variety $quantityQ');
    if (problem != null) return VoiceCompare(problem: problem);
    return VoiceCompare(
      variety: variety,
      comparison: compareMandis(candidates, quantityQ: quantityQ, costs: costs, transport: transport),
    );
  }

  @override
  Future<Cached<List<PriceRow>>> nearbyPrices(String crop, String? variety) async =>
      Cached(rows.where((r) => r.crop == crop && (variety == null || r.variety == variety)).toList(), kNow);
  @override
  Future<Cached<List<PriceRow>>> mandiLatest(int mandiId) async =>
      Cached(rows.where((r) => r.mandiId == mandiId).toList(), kNow, fromCache: true, offline: true);
  @override
  Future<Cached<ForecastBundle>> forecast({required int mandiId, required String crop, required String variety}) async {
    calls.add('forecast $mandiId $crop $variety');
    return Cached(bundle, kNow);
  }

  @override
  HoldingCosts holdingCosts(String crop) => const HoldingCosts(storagePerQDay: 3, spoilagePctPerDay: 0.1);
  @override
  Future<List<Sale>> sales() async => salesRows;
}

/// Every number in [text] (digit groups, commas removed).
Set<int> numbersIn(String text) =>
    RegExp(r'\d[\d,]*').allMatches(text).map((m) => int.parse(m[0]!.replaceAll(',', ''))).toSet();

Sale sale(String id, {required double net, double paid = 0, DateTime? due}) => Sale(
      id: id, userId: 'u1', createdAt: kNow, updatedAt: kNow, saleDate: DateTime(2026, 12, 1), crop: 'red_chilli',
      quantityQ: 10, finalPrice: net / 10, netReceived: net, stage: SaleStage.sold,
      paymentStatus: paid >= net ? PaymentStatus.paid : (paid > 0 ? PaymentStatus.partial : PaymentStatus.pending),
      amountPaid: paid, dueDate: due,
    );

void main() {
  group('where_to_sell', () {
    test('numbers come only from the Compare calculation', () async {
      final d = FakeData();
      final a = await answerVoice(
          const VoiceQuery(intent: VoiceIntent.whereToSell, crop: 'red_chilli', quantityQ: 50), d, en);
      final cmp = compareMandis(candidates, quantityQ: 50, costs: costs, transport: transport);
      final best = cmp.best!;
      expect(best.candidate.mandiName, 'Warangal');
      expect(a.text, contains('Warangal'));
      expect(a.text, contains(formatRupees(best.breakdown.net)));
      expect(a.text, contains(formatRupees(best.moreThanNearest)));
      expect(a.text, contains('Guntur')); // nearest
      expect(numbersIn(a.text), {50, best.breakdown.net, best.moreThanNearest});
      expect(a.disclaimer, en.vaDisclaimerEstimate);
      expect(a.target, isA<CompareTarget>().having((t) => t.quantityQ, 'q', 50).having((t) => t.variety, 'v', 'Teja'));
      expect(d.calls, ['compare red_chilli Teja 50.0']);
    });

    test('missing quantity -> "How many quintals?"', () async {
      final a = await answerVoice(const VoiceQuery(intent: VoiceIntent.whereToSell, crop: 'red_chilli'), FakeData(), en);
      expect(a.ask, VoiceAsk.quantity);
      expect(a.text, en.vaAskQuantity);
    });

    test('missing crop: the only profile crop is used, else asked', () async {
      final one = await answerVoice(
          const VoiceQuery(intent: VoiceIntent.whereToSell, quantityQ: 50), FakeData(crops: ['red_chilli']), en);
      expect(one.isQuestion, isFalse);
      expect(one.query.crop, 'red_chilli');
      final two = await answerVoice(const VoiceQuery(intent: VoiceIntent.whereToSell, quantityQ: 50), FakeData(), en);
      expect(two.ask, VoiceAsk.crop);
    });

    test('after 2 follow-ups: no more questions, a button to the right screen', () async {
      final a = await answerVoice(const VoiceQuery(intent: VoiceIntent.whereToSell, crop: 'red_chilli'), FakeData(), en,
          followUps: 2);
      expect(a.isQuestion, isFalse);
      expect(a.text, en.vaGiveUp);
      expect(a.target, isA<CompareTarget>().having((t) => t.crop, 'crop', 'red_chilli'));
    });

    test('no location -> asks to set the village', () async {
      final d = FakeData()..problem = CompareProblem.noLocation;
      final a = await answerVoice(
          const VoiceQuery(intent: VoiceIntent.whereToSell, crop: 'red_chilli', quantityQ: 50), d, en);
      expect(a.text, en.vaNeedLocation);
    });
  });

  group('price_at_mandi', () {
    test('named mandi: latest price from the data (offline copy is marked)', () async {
      final a = await answerVoice(
          const VoiceQuery(intent: VoiceIntent.priceAtMandi, crop: 'red_chilli', mandi: 'guntur'), FakeData(), en);
      expect(a.text, contains('Guntur'));
      expect(a.text, contains('₹27,413'));
      expect(a.text, contains('yesterday'));
      expect(numbersIn(a.text), {27413});
      expect(a.offline, isTrue);
      expect(a.target, isA<MandiTarget>().having((t) => t.mandiId, 'id', 1));
    });

    test('no mandi said -> nearest with a recent price', () async {
      final a = await answerVoice(const VoiceQuery(intent: VoiceIntent.priceAtMandi, crop: 'red_chilli'), FakeData(), en);
      expect(a.text, contains('Guntur'));
      expect(a.text, contains(en.vaNearestNote));
    });

    test('unknown mandi name -> says so, then the nearest', () async {
      final a = await answerVoice(
          const VoiceQuery(intent: VoiceIntent.priceAtMandi, crop: 'red_chilli', mandi: 'Atlantis'), FakeData(), en);
      expect(a.text, startsWith(en.vaMandiNotFound('Atlantis')));
      expect(a.text, contains('₹27,413'));
    });

    test('no data for the crop', () async {
      final a = await answerVoice(const VoiceQuery(intent: VoiceIntent.priceAtMandi, crop: 'onion'), FakeData(), en);
      expect(a.text, en.vaNoPriceNear(en.cropOnion));
      expect(numbersIn(a.text), isEmpty);
    });
  });

  group('check_offer', () {
    test('assessOffer verdict + difference for the quantity', () async {
      final a = await answerVoice(
          const VoiceQuery(
              intent: VoiceIntent.checkOffer, crop: 'red_chilli', mandi: 'Guntur', offerPrice: 26500, quantityQ: 40),
          FakeData(),
          en);
      // modal 27413: 26500 >= 0.95 x 27413 (26042) -> slightly below; 913 less per q, 36520 for 40 q
      expect(a.text, contains(en.verdictSlightlyBelow));
      expect(a.text, contains('₹913'));
      expect(a.text, contains('₹36,520'));
      expect(numbersIn(a.text), {26500, 27413, 913, 40, 36520});
      expect(a.disclaimer, en.offerInfoOnly);
      expect(a.target, isA<CheckOfferTarget>().having((t) => t.offer, 'offer', 26500).having((t) => t.mandi?.id, 'm', 1));
    });

    test('missing offer -> asks for it', () async {
      final a = await answerVoice(const VoiceQuery(intent: VoiceIntent.checkOffer, crop: 'red_chilli'), FakeData(), en);
      expect(a.ask, VoiceAsk.offerPrice);
    });
  });

  group('sell_or_wait', () {
    test('forecast headline for the mandi; disclaimer always', () async {
      final d = FakeData()
        ..bundle = ForecastBundle(rows: [
          forecastRow(h: 1, low: 27000, mid: 27450, high: 27900, last: 27413),
          forecastRow(h: 7, low: 27300, mid: 28600, high: 29900, last: 27413),
        ]);
      final a = await answerVoice(
          const VoiceQuery(intent: VoiceIntent.sellOrWait, crop: 'red_chilli', mandi: 'Guntur'), d, en);
      expect(d.calls, ['forecast 1 red_chilli Teja']);
      expect(a.text, contains('Guntur'));
      expect(a.text, contains('waiting may help'));
      expect(a.text, contains('per quintal in 7 days'));
      expect(a.disclaimer, en.fcDisclaimer);
      expect(a.target, isA<MandiTarget>().having((t) => t.forecast, 'forecast', isTrue));
    });

    test('tier none -> "no reliable forecast", never a number', () async {
      final d = FakeData()..bundle = ForecastBundle(rows: [const HorizonForecast(horizonDays: 7)]);
      final a = await answerVoice(
          const VoiceQuery(intent: VoiceIntent.sellOrWait, crop: 'red_chilli', mandi: 'Guntur'), d, en);
      expect(a.text, contains(en.fcReasonNotReliable(en.cropRedChilli)));
      expect(numbersIn(a.text), isEmpty);
      expect(a.disclaimer, en.fcDisclaimer);
    });
  });

  group('my_dues', () {
    test('pending total + overdue count from My Sales', () async {
      final d = FakeData()
        ..salesRows = [
          sale('a', net: 100000, paid: 40000, due: DateTime(2026, 12, 5)), // 60,000 overdue
          sale('b', net: 23456), // 23,456 pending, no due date
          sale('c', net: 50000, paid: 50000), // paid
        ];
      final a = await answerVoice(const VoiceQuery(intent: VoiceIntent.myDues), d, en);
      expect(a.text, en.vaDues('₹83,456', 2, 1));
      expect(a.target, isA<ScreenTarget>().having((t) => t.screen, 's', VoiceScreen.sales));
    });

    test('nothing pending', () async {
      final a = await answerVoice(const VoiceQuery(intent: VoiceIntent.myDues), FakeData(), en);
      expect(a.text, en.vaDuesNone);
    });
  });

  group('help / unknown / open_screen', () {
    test('unknown -> ask again, then help text', () async {
      final first = await answerVoice(const VoiceQuery(), FakeData(), en);
      expect(first.ask, VoiceAsk.again);
      final last = await answerVoice(const VoiceQuery(), FakeData(), en, followUps: 2);
      expect(last.text, en.vaHelp);
    });

    test('help', () async {
      expect((await answerVoice(const VoiceQuery(intent: VoiceIntent.help), FakeData(), te)).text, te.vaHelp);
    });

    test('open screen navigates at once', () async {
      final a = await answerVoice(
          const VoiceQuery(intent: VoiceIntent.openScreen, screen: VoiceScreen.pooling), FakeData(), en);
      expect(a.navigateNow, isTrue);
      expect(a.target, isA<ScreenTarget>().having((t) => t.screen, 's', VoiceScreen.pooling));
    });
  });

  test('Telugu template carries the same data numbers', () async {
    final a = await answerVoice(
        const VoiceQuery(intent: VoiceIntent.priceAtMandi, crop: 'red_chilli', mandi: 'Guntur'), FakeData(), te);
    expect(a.text, contains('₹27,413'));
    expect(a.text, contains('Guntur'), reason: 'no name_te -> English name');
    expect(a.text, contains('క్వింటాలుకు'));
  });

  test('Telugu answers use mandis.name_te; English answers the English name', () async {
    final d = FakeData()..teNames = {1: 'గుంటూరు'};
    const q = VoiceQuery(intent: VoiceIntent.priceAtMandi, crop: 'red_chilli', mandi: 'Guntur');
    final t = await answerVoice(q, d, te);
    expect(t.text, startsWith('గుంటూరు మార్కెట్‌లో'));
    expect(t.text, isNot(contains('Guntur')));
    final e = await answerVoice(q, d, en);
    expect(e.text, contains('Guntur'));
    expect(e.text, isNot(contains('గుంటూరు')));
  });

  group('sell_or_wait follows the forecast tiers (chilli: 1/3 days direction, 7 days range)', () {
    FakeData chilli({bool rise7 = true}) => FakeData()
      ..bundle = ForecastBundle(rows: [
        forecastRow(h: 1, low: 27100, mid: 27300, high: 27500, last: 27413), // down a little
        forecastRow(h: 3, low: 27200, mid: 27400, high: 27700, last: 27413),
        forecastRow(h: 7, low: 27300, mid: 29600, high: 31900, last: 27413, tier: ForecastTier.range),
      ]);

    test('a big rise on the range-tier 7-day horizon is never "waiting may help"', () async {
      for (final l in [en, te]) {
        final a = await answerVoice(
            const VoiceQuery(intent: VoiceIntent.sellOrWait, crop: 'red_chilli', mandi: 'Guntur'), chilli(), l);
        expect(a.text, isNot(contains(l == te ? 'ఆగితే' : 'waiting may help')));
        expect(a.text, contains(l.fcHeadSellReasonable), reason: 'headline from the direction horizons only');
        expect(a.text, isNot(contains('₹')));
      }
    });

    test('farmer asks about 7 days (range) -> "can\'t say clearly", then the direction answer', () async {
      final a = await answerVoice(
          const VoiceQuery(intent: VoiceIntent.sellOrWait, crop: 'red_chilli', mandi: 'Guntur', horizonDays: 7),
          chilli(), te);
      expect(a.text, startsWith('7 రోజులకు ధర పెరుగుతుందా తగ్గుతుందా స్పష్టంగా చెప్పలేం.'));
      expect(a.text, isNot(contains('ఎక్కువ రావచ్చు')));
    });

    test('only range horizons -> "can\'t say clearly", no amount', () async {
      final d = FakeData()
        ..bundle = ForecastBundle(rows: [
          forecastRow(h: 7, low: 27300, mid: 29600, high: 31900, last: 27413, tier: ForecastTier.range),
        ]);
      final a = await answerVoice(
          const VoiceQuery(intent: VoiceIntent.sellOrWait, crop: 'red_chilli', mandi: 'Guntur'), d, te);
      expect(a.text, 'Guntur మార్కెట్‌లో ఎండు మిర్చి: ధర పెరుగుతుందా తగ్గుతుందా స్పష్టంగా చెప్పలేం.');
      expect(a.disclaimer, te.fcDisclaimer);
    });

    test('direction-tier 3-day rise -> "waiting may help" with the 3-day amount', () async {
      final d = FakeData()
        ..bundle = ForecastBundle(rows: [
          forecastRow(h: 3, low: 27400, mid: 28100, high: 28800, last: 27413),
          forecastRow(h: 7, low: 27300, mid: 31000, high: 33000, last: 27413, tier: ForecastTier.range),
        ]);
      final a = await answerVoice(
          const VoiceQuery(intent: VoiceIntent.sellOrWait, crop: 'red_chilli', mandi: 'Guntur'), d, te);
      expect(a.text, contains('3 రోజులు ఆగితే'));
      expect(a.text, isNot(contains('7 రోజులు')));
    });
  });

  group('Telugu wording', () {
    test('price date: yesterday / day before / a date', () async {
      for (final (date, word) in [
        (DateTime(2026, 12, 7), 'నిన్నటి ధర'),
        (DateTime(2026, 12, 6), 'మొన్నటి ధర'),
        (DateTime(2026, 12, 4), '4వ తేదీ ధర'),
      ]) {
        final d = FakeData()
          ..rows = [priceRow(mandiId: 1, mandi: 'Guntur', variety: 'Teja', date: date, modal: 27413, min: 26511, km: 12)];
        final a = await answerVoice(
            const VoiceQuery(intent: VoiceIntent.priceAtMandi, crop: 'red_chilli', mandi: 'Guntur'), d, te);
        expect(a.text, contains(word));
      }
    });

    test('offer sentence', () async {
      final a = await answerVoice(
          const VoiceQuery(
              intent: VoiceIntent.checkOffer, crop: 'red_chilli', mandi: 'Guntur', offerPrice: 26500, quantityQ: 40),
          FakeData(),
          te);
      expect(a.text, startsWith('Guntur మార్కెట్‌లో వ్యాపారి ఇస్తున్న ₹26,500 ధర కొంచెం తక్కువ.'));
    });
  });
}
