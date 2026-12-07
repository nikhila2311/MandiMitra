import 'dart:io' show SocketException;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mandimitra/core/locale.dart';
import 'package:mandimitra/core/router.dart';
import 'package:mandimitra/core/theme.dart';
import 'package:mandimitra/features/compare/compare_logic.dart';
import 'package:mandimitra/features/forecast/forecast_card.dart';
import 'package:mandimitra/features/forecast/forecast_logic.dart';
import 'package:mandimitra/features/forecast/forecast_repository.dart';
import 'package:mandimitra/features/prices/price_logic.dart' show formatDay;
import 'package:mandimitra/features/prices/price_models.dart';
import 'package:mandimitra/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

const offline = SocketException('Failed host lookup');
final now = DateTime(2026, 12, 6, 10);
final located = completeProfile.copyWith(lat: 16.30, lng: 80.44, cropVarieties: {'red_chilli': 'Red'});
const disclaimer = 'Price forecasts are estimates, not guarantees. Decide based on your own situation.';

/// Red chilli "Red" at mandi 7, latest ₹27,000. Default red chilli holding cost is
/// ₹3 + 0.1% × 27,000 = ₹30 per quintal per day.
///   h1: mid +400 -> gain 370/q, low 26,800 >= 26,190 -> wait
///   h3: mid +200 -> gain 110/q -> wait (smaller)
///   h5: range tier; h7: unpublished
List<HorizonForecast> chilli({String crop = 'red_chilli'}) => [
      forecastRow(h: 1, low: 26800, mid: 27400, high: 27900, last: 27000, mae: 744, coverage: 0.79),
      forecastRow(h: 3, low: 26500, mid: 27200, high: 27900, last: 27000, mae: 835, coverage: 0.78),
      forecastRow(h: 5, low: 26000, mid: 27100, high: 28200, last: 27000, tier: ForecastTier.range, mae: 940),
      const HorizonForecast(horizonDays: 7, metricsTier: ForecastTier.none, maeModel: 1027, coverage: 0.78),
    ];

FakeForecasts fx([Map<String, List<HorizonForecast>>? m]) => FakeForecasts(m ?? {'7|red_chilli|Red': chilli()});

Future<ProviderContainer> pumpCard(WidgetTester t, FakeForecasts f,
    {String crop = 'red_chilli', String? variety = 'Red', double? qty, String lang = 'en', bool compact = false,
    Size size = const Size(480, 1600)}) async {
  final c = await pumpApp(t,
      auth: FakeAuth(userId: 'u1'),
      profiles: FakeProfiles({'u1': located.copyWith(language: lang)}),
      forecasts: f,
      now: now,
      prefs: {'language': lang});
  await t.binding.setSurfaceSize(size);
  await t.pumpWidget(UncontrolledProviderScope(
    container: c,
    child: MaterialApp(
      theme: buildTheme(),
      locale: Locale(lang),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: Scaffold(
        body: ListView(children: [
          ForecastCard(mandiId: 7, crop: crop, variety: variety, quantityQ: qty, compact: compact),
        ]),
      ),
    ),
  ));
  await t.pumpAndSettle();
  return c;
}

Future<void> tap(WidgetTester t, String key) async {
  await t.ensureVisible(find.byKey(Key(key)));
  await t.pumpAndSettle();
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

String textOf(WidgetTester t, String key) => t.widget<Text>(find.byKey(Key(key))).data!;

void main() {
  testWidgets('shows range (low–high) with the middle, today, accuracy, verdicts, disclaimer', (t) async {
    await pumpCard(t, fx());
    expect(textOf(t, 'fc-range-1'), '₹26,800 – ₹27,900');
    expect(find.text('(middle ₹27,400)'), findsOneWidget);
    expect(textOf(t, 'fc-range-5'), '₹26,000 – ₹28,200');
    expect(textOf(t, 'fc-today'), 'Latest price ₹27,000 (${formatDay(DateTime(2026, 12, 6))})');
    expect(textOf(t, 'fc-tested-1'),
        'Model tested on the last 6 months: typical error ±₹744/q (79% of the time the real price fell inside this range)');
    // headline = the largest "wait" gain (tomorrow: +₹370 per quintal)
    expect(find.byKey(const Key('fc-verdict-waitMayHelp')), findsOneWidget);
    expect(find.text('Waiting may help: about +₹370 per quintal by tomorrow (not certain)'), findsWidgets);
    expect(find.byKey(const Key('fc-row-verdict-5-rangeOnly')), findsOneWidget);
    expect(find.text('Likely range only — no clear up or down trend'), findsOneWidget);
    // unpublished horizon: no number, says so
    expect(find.byKey(const Key('fc-range-7')), findsNothing);
    expect(find.text('In 7 days: No reliable forecast this far ahead'), findsOneWidget);
    expect(find.text(disclaimer), findsOneWidget);
    expect(find.byKey(const Key('fc-spoilage-warning')), findsNothing);
  });

  testWidgets('quantity known -> totals for the quantity', (t) async {
    await pumpCard(t, fx(), qty: 10);
    expect(find.text('Waiting may help: about +₹3,700 by tomorrow (not certain)'), findsWidgets);
  });

  testWidgets('unpublished crop -> "No reliable forecast" (crop not reliable), never a number; disclaimer', (t) async {
    await pumpCard(t, FakeForecasts());
    expect(find.text("No reliable forecast: our tests show Red chilli prices can't be forecast reliably yet."),
        findsOneWidget);
    expect(find.byKey(const Key('fc-none')), findsOneWidget);
    expect(find.textContaining('₹2'), findsNothing);
    expect(find.text(disclaimer), findsOneWidget);
  });

  testWidgets('no variety -> no forecast lookup, "No reliable forecast" + disclaimer', (t) async {
    final f = FakeForecasts();
    await pumpCard(t, f, variety: null);
    expect(f.calls, isEmpty);
    expect(find.text('No reliable forecast: no Red chilli variety is known at this mandi.'), findsOneWidget);
    expect(find.text(disclaimer), findsOneWidget);
  });

  testWidgets('disclaimer visible while loading and on error', (t) async {
    final f = fx()..failWith = Exception('boom');
    await pumpCard(t, f);
    expect(find.text(disclaimer), findsOneWidget);
    expect(find.text('Forecast could not be loaded. Please try again later.'), findsOneWidget);
  });

  testWidgets('raising the holding cost flips "wait" to "sell now"; remembered per user', (t) async {
    final c = await pumpCard(t, fx());
    expect(find.byKey(const Key('fc-verdict-waitMayHelp')), findsOneWidget);
    await tap(t, 'fc-edit-costs');
    await t.enterText(find.byKey(const Key('fc-storage')), '400'); // 400 + 27 > 400/q gain tomorrow
    await t.pumpAndSettle();
    await tap(t, 'fc-save-costs');
    expect(find.byKey(const Key('fc-verdict-waitMayHelp')), findsNothing);
    expect(find.byKey(const Key('fc-verdict-sellNowReasonable')), findsOneWidget);
    expect(find.text('Selling now looks reasonable'), findsWidgets);
    expect(c.read(sharedPrefsProvider).getDouble('hold_storage:u1:red_chilli'), 400);
    expect(c.read(holdingCostsProvider('red_chilli')).storagePerQDay, 400);
    // back to the starting values
    await tap(t, 'fc-edit-costs');
    await tap(t, 'fc-use-defaults');
    expect(find.byKey(const Key('fc-verdict-waitMayHelp')), findsOneWidget);
  });

  testWidgets('"I need the money now" -> "Selling now", ranges still visible; switch shared by crops', (t) async {
    final c = await pumpCard(t, fx());
    await tap(t, 'fc-money-now');
    expect(find.byKey(const Key('fc-verdict-sellNow')), findsOneWidget);
    expect(find.text('Selling now — you need the money now'), findsWidgets);
    expect(find.byKey(const Key('fc-range-1')), findsOneWidget);
    expect(find.byKey(const Key('fc-range-5')), findsOneWidget);
    // the range-only row never gets a verdict, not even "sell now"
    expect(find.byKey(const Key('fc-row-verdict-5-rangeOnly')), findsOneWidget);
    expect(find.byKey(const Key('fc-row-verdict-5-sellNow')), findsNothing);
    expect(find.byKey(const Key('fc-row-verdict-1-sellNow')), findsOneWidget);
    expect(c.read(holdingCostsProvider('paddy')).needMoneyNow, isTrue);
    expect(find.text(disclaimer), findsOneWidget);
  });

  testWidgets('offline: last forecast shown from the phone with its date', (t) async {
    final f = fx();
    final c = await pumpCard(t, f);
    expect(find.byKey(const Key('fc-saved')), findsNothing);
    f.failWith = offline;
    c.invalidate(forecastProvider((mandiId: 7, crop: 'red_chilli', variety: 'Red')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('fc-saved')), findsOneWidget);
    expect(find.textContaining('Saved forecast from'), findsOneWidget);
    expect(textOf(t, 'fc-range-1'), '₹26,800 – ₹27,900');
    expect(find.text(disclaimer), findsOneWidget);
  });

  testWidgets('offline with nothing saved -> says so, no numbers', (t) async {
    await pumpCard(t, fx()..failWith = offline);
    expect(find.text('Forecast not saved on this phone. Connect to the internet to load it.'), findsOneWidget);
    expect(find.byKey(const Key('fc-range-1')), findsNothing);
    expect(find.text(disclaimer), findsOneWidget);
  });

  testWidgets('tomato/onion: extra spoilage warning', (t) async {
    await pumpCard(t, fx({'7|tomato|Local': chilli()}), crop: 'tomato', variety: 'Local');
    expect(find.byKey(const Key('fc-spoilage-warning')), findsOneWidget);
    expect(find.textContaining('Tomato spoils quickly'), findsOneWidget);
  });

  testWidgets('compact (Compare): headline + disclaimer, details on tap', (t) async {
    await pumpCard(t, fx(), compact: true);
    expect(find.byKey(const Key('fc-verdict-waitMayHelp')), findsOneWidget);
    expect(find.byKey(const Key('fc-range-1')), findsNothing);
    expect(find.text(disclaimer), findsOneWidget);
    await tap(t, 'fc-details-7');
    expect(find.byKey(const Key('fc-range-1')), findsOneWidget);
    expect(find.byKey(const Key('fc-money-now')), findsOneWidget);
  });

  testWidgets('range-only card with "I need the money now": no verdict anywhere', (t) async {
    final rows = [
      for (final h in const [1, 3, 5, 7])
        forecastRow(h: h, low: 7000, mid: 7150, high: 7300, last: 7100, tier: ForecastTier.range, mae: 110),
    ];
    await pumpCard(t, FakeForecasts({'7|cotton|Cotton (Unginned)': rows}), crop: 'cotton', variety: 'Cotton (Unginned)');
    await tap(t, 'fc-money-now');
    expect(find.byKey(const Key('fc-verdict-rangeOnly')), findsOneWidget);
    expect(find.text('Selling now — you need the money now'), findsNothing);
    for (final h in const [1, 3, 5, 7]) {
      expect(find.byKey(Key('fc-row-verdict-$h-rangeOnly')), findsOneWidget);
      expect(find.byKey(Key('fc-gain-$h')), findsNothing);
    }
  });

  testWidgets('no "wait" anywhere + a sell-now row -> "No clear benefit in waiting" headline', (t) async {
    // Kothabommali-like paddy: 1/3 days sell now, 5 days uncertain, 7 days range only
    final rows = [
      forecastRow(h: 1, low: 2380, mid: 2400, high: 2420, last: 2400, mae: 53),
      forecastRow(h: 3, low: 2370, mid: 2402, high: 2440, last: 2400, mae: 62),
      forecastRow(h: 5, low: 2200, mid: 2440, high: 2600, last: 2400, mae: 69),
      forecastRow(h: 7, low: 2300, mid: 2420, high: 2550, last: 2400, tier: ForecastTier.range, mae: 77),
    ];
    await pumpCard(t, FakeForecasts({'7|paddy|Common': rows}), crop: 'paddy', variety: 'Common');
    expect(find.byKey(const Key('fc-verdict-sellNowReasonable')), findsOneWidget);
    expect(find.text('No clear benefit in waiting — selling now looks reasonable'), findsOneWidget);
    expect(find.byKey(const Key('fc-row-verdict-5-uncertain')), findsOneWidget);
    expect(find.byKey(const Key('fc-row-verdict-1-sellNowReasonable')), findsOneWidget);
  });

  testWidgets('Pendurthi paddy ₹2,441–₹2,441: shown as ± MAE/2, flat price note', (t) async {
    final rows = [
      forecastRow(h: 1, low: 2441, mid: 2441, high: 2441, last: 2441, mae: 53),
      forecastRow(h: 3, low: 2441, mid: 2441, high: 2441, last: 2441, mae: 62),
    ];
    final history = [
      for (var i = 0; i < 9; i++)
        HistoryPoint(date: DateTime(2026, 11, 26 + i), min: 2400, max: 2460, modal: i == 0 ? 2400 : 2441),
    ];
    final c = await pumpApp(t,
        auth: FakeAuth(userId: 'u1'), profiles: FakeProfiles({'u1': located}),
        forecasts: FakeForecasts({'7|paddy|Common': rows}), prices: FakePrices(history: history), now: now);
    await t.binding.setSurfaceSize(const Size(480, 1600));
    await t.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: MaterialApp(
        theme: buildTheme(),
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: const Scaffold(body: SingleChildScrollView(child: ForecastCard(mandiId: 7, crop: 'paddy', variety: 'Common'))),
      ),
    ));
    await t.pumpAndSettle();
    expect(textOf(t, 'fc-range-1'), '₹2,415 – ₹2,468'); // 2441 ± 26.5 (rounded)
    expect(textOf(t, 'fc-range-3'), '₹2,410 – ₹2,472'); // 2441 ± 31
    expect(find.text('₹2,441 – ₹2,441'), findsNothing);
    expect(textOf(t, 'fc-steady'), 'Price has been steady at ₹2,441 recently; small changes are possible.');
  });

  testWidgets('wide intervals: no history lookup, no steady note', (t) async {
    await pumpCard(t, fx());
    expect(find.byKey(const Key('fc-steady')), findsNothing);
  });

  for (final lang in const ['en', 'te']) {
    testWidgets('no forecast says the real reason ($lang)', (t) async {
      final te = lang == 'te';
      const published = [
        HorizonForecast(horizonDays: 1, metricsTier: ForecastTier.range),
        HorizonForecast(horizonDays: 7),
      ];
      // Kuber cotton: cotton is published, this mandi never had a forecast
      final f = FakeForecasts({'7|cotton|Cotton (Unginned)': published});
      await pumpCard(t, f, crop: 'cotton', variety: 'Cotton (Unginned)', lang: lang);
      expect(f.lastDateCalls, ['7|cotton|Cotton (Unginned)']);
      expect(find.text(te ? 'నమ్మదగిన అంచనా లేదు: ఈ మండీలో పత్తి ధరల చరిత్ర ఇంకా సరిపడా లేదు.'
          : 'No reliable forecast: not enough price history for Cotton at this mandi yet.'), findsOneWidget);
      expect(find.textContaining(te ? 'ఈ పంటకు' : 'for this crop'), findsNothing);

      // forecast once, mandi stopped reporting -> out of date, with the date
      final g = FakeForecasts({'7|cotton|Cotton (Unginned)': published}, {'7|cotton|Cotton (Unginned)': DateTime(2026, 11, 20)});
      await pumpCard(t, g, crop: 'cotton', variety: 'Cotton (Unginned)', lang: lang);
      expect(find.textContaining(te ? 'పాతది' : 'is out of date'), findsOneWidget);
      expect(find.textContaining(formatDay(DateTime(2026, 11, 20))), findsOneWidget);

      // onion (tier none everywhere) -> crop not reliable; no extra lookup
      final o = FakeForecasts();
      await pumpCard(t, o, crop: 'onion', variety: 'Local', lang: lang);
      expect(o.lastDateCalls, isEmpty);
      expect(find.textContaining(te ? 'మా పరీక్షల ప్రకారం ఉల్లి' : 'our tests show Onion prices'), findsOneWidget);
    });
  }

  testWidgets('Telugu text', (t) async {
    await pumpCard(t, fx(), lang: 'te');
    expect(find.text('ఇప్పుడే అమ్మాలా లేక ఆగాలా?'), findsOneWidget);
    expect(find.text('ధర అంచనాలు అంచనాలు మాత్రమే, హామీ కాదు. మీ పరిస్థితిని బట్టి నిర్ణయం తీసుకోండి.'), findsOneWidget);
    expect(find.textContaining('ఆగితే లాభం ఉండొచ్చు'), findsWidgets);
  });

  group('on the screens', () {
    testWidgets('mandi detail: card for the chart crop + variety', (t) async {
      final f = fx();
      final c = await pumpApp(t,
          auth: FakeAuth(userId: 'u1'),
          profiles: FakeProfiles({'u1': located}),
          prices: FakePrices(rows: [priceRow(mandiId: 7, date: DateTime(2026, 12, 6), modal: 27000)]),
          forecasts: f,
          now: now);
      c.read(routerProvider).go('${Routes.mandis}/mandi/7');
      await t.pumpAndSettle();
      await t.scrollUntilVisible(find.byKey(const Key('fc-disclaimer')), 300,
          scrollable: find.descendant(of: find.byKey(const Key('detail-list')), matching: find.byType(Scrollable)).first);
      expect(f.calls, contains('7|red_chilli|Red'));
      expect(find.byKey(const Key('forecast-card-7')), findsOneWidget);
      expect(find.byKey(const Key('fc-verdict-waitMayHelp')), findsOneWidget);
    });

    testWidgets('check offer: card for the picked mandi with the quantity', (t) async {
      final f = fx();
      final c = await pumpApp(t,
          auth: FakeAuth(userId: 'u1'),
          profiles: FakeProfiles({'u1': located}),
          prices: FakePrices(
            rows: [priceRow(mandiId: 7, date: DateTime(2026, 12, 6), modal: 27000, km: 5)],
            varieties: {'red_chilli': const [VarietyCount('Red', 40)]},
          ),
          forecasts: f,
          now: now);
      c.read(routerProvider).push(Routes.checkOffer);
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('offer-qty')), '10');
      await t.pumpAndSettle();
      await t.scrollUntilVisible(find.byKey(const Key('fc-disclaimer')), 300,
          scrollable: find.descendant(of: find.byKey(const Key('offer-list')), matching: find.byType(Scrollable)).first);
      expect(find.byKey(const Key('forecast-card-7')), findsOneWidget);
      expect(find.text('Waiting may help: about +₹3,700 by tomorrow (not certain)'), findsWidgets);
    });

    testWidgets('compare: compact card on each result', (t) async {
      final f = FakeForecasts({'2|red_chilli|Red': chilli()});
      final cmp = FakeCompare(candidates: [
        Candidate(mandiId: 2, mandiName: 'Guntur', district: 'Guntur', state: 'Andhra Pradesh', lat: 16.2, lng: 80.0,
            variety: 'Red', grade: 'FAQ', arrivalDate: DateTime(2026, 12, 5), modalPrice: 27000, minPrice: 26500,
            maxPrice: 27500, daysOld: 1, straightKm: 20, roadKm: 26, roadMinutes: 40),
      ]);
      await pumpApp(t,
          auth: FakeAuth(userId: 'u1'),
          profiles: FakeProfiles({'u1': located}),
          prices: FakePrices(varieties: {'red_chilli': const [VarietyCount('Red', 40)]}),
          compare: cmp,
          forecasts: f,
          now: now);
      await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Compare')));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('qty-field')), '10');
      await t.pumpAndSettle();
      final list = find.descendant(of: find.byKey(const Key('compare-list')), matching: find.byType(Scrollable)).first;
      await t.scrollUntilVisible(find.byKey(const Key('forecast-card-2')), 300, scrollable: list);
      expect(f.calls, contains('2|red_chilli|Red'));
      expect(find.byKey(const Key('fc-verdict-waitMayHelp')), findsOneWidget);
      expect(find.byKey(const Key('fc-range-1')), findsNothing); // compact
    });
  });

  group('360dp', () {
    setUpAll(loadAppFonts);
    for (final lang in ['en', 'te']) {
      testWidgets('card, details and costs sheet fit at 360dp ($lang)', (t) async {
        await pumpCard(t, fx({'7|tomato|Local': chilli()}),
            crop: 'tomato', variety: 'Local', qty: 125.5, lang: lang, size: const Size(360, 740));
        expect(t.takeException(), isNull, reason: 'card ($lang)');
        await t.scrollUntilVisible(find.byKey(const Key('fc-disclaimer')), 200,
            scrollable: find.byType(Scrollable).first);
        expect(t.takeException(), isNull);
        await tap(t, 'fc-money-now');
        expect(t.takeException(), isNull, reason: 'money now ($lang)');
        await tap(t, 'fc-edit-costs');
        expect(find.byKey(const Key('fc-save-costs')), findsOneWidget);
        expect(t.takeException(), isNull, reason: 'costs sheet ($lang)');
      });

      testWidgets('compact + no-forecast states fit at 360dp ($lang)', (t) async {
        await pumpCard(t, FakeForecasts(), lang: lang, compact: true, size: const Size(360, 740));
        expect(t.takeException(), isNull);
        await pumpCard(t, fx()..failWith = offline, lang: lang, size: const Size(360, 740));
        expect(t.takeException(), isNull);
      });
    }
  });
}
