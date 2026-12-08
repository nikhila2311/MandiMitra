import 'dart:io' show SocketException;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mandimitra/core/locale.dart' show sharedPrefsProvider;
import 'package:mandimitra/core/router.dart';
import 'package:mandimitra/features/auth/session.dart';
import 'package:mandimitra/features/compare/compare_logic.dart';
import 'package:mandimitra/features/pooling/pooling_models.dart';
import 'package:mandimitra/features/prices/price_logic.dart' show formatRupees;
import 'package:mandimitra/features/prices/price_models.dart';
import 'package:mandimitra/features/profile/profile.dart';
import 'package:mandimitra/features/sales/sale.dart';
import 'package:mandimitra/features/voice/voice_controller.dart' show answerLangKey;
import 'package:mandimitra/features/voice/voice_models.dart';
import 'package:mandimitra/features/voice/voice_services.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

final now = DateTime(2026, 12, 8, 10);
final located = completeProfile.copyWith(lat: 16.30, lng: 80.44, cropVarieties: {'red_chilli': 'Red'});

// ------------------------------------------------------------------ fakes

class FakeSpeech implements SpeechInput {
  SttStart result = SttStart.ok;
  final locales = <String>[];
  void Function(String, bool)? _onResult;
  void Function(SttError)? _onError;
  void Function()? _onDone;
  String _last = '';

  @override
  Future<SttStart> start({
    required String localeId,
    required void Function(String words, bool isFinal) onResult,
    required void Function(SttError e) onError,
    required void Function() onDone,
  }) async {
    locales.add(localeId);
    _onResult = onResult;
    _onError = onError;
    _onDone = onDone;
    return result;
  }

  void partial(String w) => _onResult!(_last = w, false);
  void say(String w) => _onResult!(_last = w, true);
  void fail(SttError e) => _onError!(e);

  @override
  Future<void> stop() async {
    if (_last.isNotEmpty) _onResult?.call(_last, true);
    _onDone?.call();
  }

  @override
  Future<void> cancel() async {}
}

class FakeTts implements VoiceTts {
  bool te = true, en = true;
  final spoken = <(String, String)>[];
  int stops = 0;
  @override
  Future<bool> available(String lang) async => lang == 'te' ? te : en;
  @override
  Future<void> speak(String text, String lang) async => spoken.add((text, lang));
  @override
  Future<void> stop() async => stops++;
  int settingsOpened = 0;
  @override
  Future<void> openSettings() async => settingsOpened++;
}

class FakeIntent implements VoiceIntentRepository {
  /// transcript -> server answer; missing = server failure (null).
  final replies = <String, VoiceQuery>{};
  final calls = <String>[];

  /// Simulates a slow server (longer than the app's 4 s wait = timeout).
  Duration? delay;
  @override
  Future<VoiceQuery?> understand({required String transcript, required String language, required List<String> crops}) async {
    calls.add(transcript);
    if (delay != null) await Future<void>.delayed(delay!);
    return replies[transcript];
  }
}

VoiceQuery gem(VoiceIntent i, {String? crop, double? q, String? mandi, double? offer, VoiceScreen? screen}) => VoiceQuery(
    intent: i, crop: crop, quantityQ: q, mandi: mandi, offerPrice: offer, screen: screen, confidence: 0.9,
    source: VoiceSource.gemini);

// ------------------------------------------------------------------ app data

Candidate cand(int id, String name, double price, double roadKm) => Candidate(
      mandiId: id, mandiName: name, district: name, state: 'Andhra Pradesh', lat: 16.0 + id / 10, lng: 80.0,
      variety: 'Red', grade: 'FAQ', arrivalDate: DateTime(2026, 12, 7), modalPrice: price, minPrice: price - 500,
      maxPrice: price + 500, daysOld: 1, straightKm: roadKm / 1.3, roadKm: roadKm, roadMinutes: roadKm * 1.5,
    );

final cands = [cand(1, 'Guntur', 27500, 10), cand(2, 'Warangal', 29900, 250), cand(3, 'Khammam', 28200, 180)];
const mandis = [
  Mandi(id: 1, name: 'Guntur', district: 'Guntur', state: 'Andhra Pradesh', lat: 16.3, lng: 80.45, geocodeStatus: 'ok', nameTe: 'గుంటూరు'),
  // no name_te yet: Telugu answers fall back to the English name
  Mandi(id: 2, name: 'Warangal', district: 'Warangal', state: 'Telangana', lat: 17.97, lng: 79.6, geocodeStatus: 'ok'),
  Mandi(id: 3, name: 'Khammam', district: 'Khammam', state: 'Telangana', lat: 17.25, lng: 80.15, geocodeStatus: 'ok'),
];

/// Net the Compare tab computes for [q] quintals at the best mandi (FakeCompare defaults, first vehicle).
CompareResult bestFor(double q) => compareMandis(cands,
        quantityQ: q,
        costs: const CostSettings(commissionPct: 1, marketFeePct: 1, hamaliPerQ: 15, weighingPerQ: 3, miscPerQ: 5),
        transport: OwnVehicle(testVehicles.first))
    .best!;

class Rig {
  final speech = FakeSpeech();
  final tts = FakeTts();
  final intent = FakeIntent();
  final prices = FakePrices(
    rows: [
      priceRow(mandiId: 1, mandi: 'Guntur', date: DateTime(2026, 12, 7), modal: 27500, km: 3),
      priceRow(mandiId: 2, mandi: 'Warangal', date: DateTime(2026, 12, 8), modal: 29900, km: 250),
    ],
    varieties: {'red_chilli': const [VarietyCount('Red', 40)]},
  );
  final sales = FakeSales();
  final forecasts = FakeForecasts({
    '1|red_chilli|Red': [
      forecastRow(h: 1, low: 27100, mid: 27550, high: 28000, last: 27500),
      forecastRow(h: 7, low: 27400, mid: 28900, high: 30400, last: 27500),
    ],
  });
  late ProviderContainer c;

  Future<void> start(WidgetTester t, {String lang = 'en', Profile? profile}) async {
    c = await pumpApp(
      t,
      auth: FakeAuth(userId: 'u1'),
      profiles: FakeProfiles({'u1': (profile ?? located).copyWith(language: lang)}),
      prices: prices,
      compare: FakeCompare(candidates: cands),
      pooling: FakePooling(mandis: mandis),
      forecasts: forecasts,
      sales: sales,
      now: now,
      prefs: {'language': lang},
      overrides: [
        speechInputProvider.overrideWithValue(speech),
        voiceTtsProvider.overrideWithValue(tts),
        voiceIntentRepositoryProvider.overrideWithValue(intent),
      ],
    );
  }

  String here() => c.read(routerProvider).state.uri.toString();
}

Future<void> openSheet(WidgetTester t) async {
  await t.tap(find.byKey(const Key('voice-mic')));
  await t.pumpAndSettle();
}

Future<void> tapKey(WidgetTester t, String key) async {
  await t.ensureVisible(find.byKey(Key(key)));
  await t.pumpAndSettle();
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

Future<void> type(WidgetTester t, String text) async {
  if (find.byKey(const Key('va-type-field')).evaluate().isEmpty) await tapKey(t, 'va-type-instead');
  await t.enterText(find.byKey(const Key('va-type-field')), text);
  await tapKey(t, 'va-type-send');
}

String answerText(WidgetTester t) => t.widget<Text>(find.byKey(const Key('va-answer-text'))).data!;
String chip(WidgetTester t, String key) =>
    t.widget<Text>(find.descendant(of: find.byKey(Key(key)), matching: find.byType(Text)).first).data!;

void main() {
  testWidgets('mic: listening -> heard -> understood chips -> answer from Compare -> spoken; edit chip; open details',
      (t) async {
    final r = Rig();
    const said = 'Where should I sell 50 quintals of chilli?';
    r.intent.replies[said] = gem(VoiceIntent.whereToSell, crop: 'red_chilli', q: 50);
    await r.start(t);
    await openSheet(t);
    expect(find.byKey(const Key('va-mic-explain')), findsOneWidget);
    expect(r.speech.locales, isEmpty, reason: 'mic only asked on tap');

    await tapKey(t, 'va-mic');
    expect(r.speech.locales, ['en_IN']);
    expect(find.byKey(const Key('va-listening')), findsOneWidget);
    r.speech.partial('Where should I sell');
    await t.pump();
    expect(find.text('“Where should I sell”'), findsOneWidget);

    r.speech.say(said);
    await t.pumpAndSettle();
    expect(r.intent.calls, isEmpty, reason: 'clear intent + crop + quantity: answered on the phone');
    expect(chip(t, 'va-chip-intent'), 'Where to sell');
    expect(chip(t, 'va-chip-crop'), 'Red chilli');
    expect(chip(t, 'va-chip-qty'), '50 q');
    final best = bestFor(50);
    expect(answerText(t), contains(best.candidate.mandiName));
    expect(answerText(t), contains(formatRupees(best.breakdown.net)));
    expect(find.byKey(const Key('va-disclaimer')), findsOneWidget);
    expect(r.tts.spoken.single.$2, 'en');
    expect(r.tts.spoken.single.$1, answerText(t));

    // edit the quantity chip -> answered again from the data, no model call
    await tapKey(t, 'va-chip-qty');
    await t.enterText(find.byKey(const Key('va-edit-field')), '80');
    await tapKey(t, 'va-edit-ok');
    expect(chip(t, 'va-chip-qty'), '80 q');
    expect(answerText(t), contains(formatRupees(bestFor(80).breakdown.net)));
    expect(r.intent.calls, isEmpty);

    await tapKey(t, 'va-open-details');
    expect(r.here(), Routes.compare);
    expect(find.byKey(const Key('voice-sheet')), findsNothing);
    expect(t.widget<TextField>(find.byKey(const Key('qty-field'))).controller!.text, '80');
  });

  testWidgets('follow-up question, then max 2 follow-ups and a button', (t) async {
    final r = Rig();
    r.intent.replies['where to sell chilli'] = gem(VoiceIntent.whereToSell, crop: 'red_chilli');
    r.intent.replies['where should I sell'] = gem(VoiceIntent.whereToSell);
    await r.start(t);
    await openSheet(t);
    await type(t, 'where to sell chilli');
    expect(find.byKey(const Key('va-question')), findsOneWidget);
    expect(answerText(t), 'How many quintals?');
    expect(r.tts.spoken.last.$1, 'How many quintals?');
    expect(find.byKey(const Key('va-type-field')), findsOneWidget, reason: 'reply box opens for a question');
    await type(t, '50');
    expect(find.byKey(const Key('va-answer')), findsOneWidget);
    expect(chip(t, 'va-chip-qty'), '50 q');
    expect(r.intent.calls, ['where to sell chilli'], reason: 'follow-up replies are parsed on the phone');

    // crop and quantity both missing, two unclear replies -> stop asking
    await type(t, 'where should I sell');
    expect(answerText(t), 'Which crop is it?');
    await type(t, 'hmm');
    expect(answerText(t), 'Which crop is it?');
    await type(t, 'I do not know');
    expect(find.byKey(const Key('va-question')), findsNothing);
    expect(answerText(t), contains("couldn't get all the details"));
    await tapKey(t, 'va-open-details');
    expect(r.here(), Routes.compare);
  });

  testWidgets('type instead, Telugu: local parser when the server fails; TTS speaks numbers as Telugu words',
      (t) async {
    final r = Rig();
    await r.start(t, lang: 'te');
    await openSheet(t);
    await type(t, 'గుంటూరులో మిర్చి ధర ఎంత?');
    expect(r.intent.calls, isEmpty); // crop + price question: the local parser is sure
    expect(answerText(t), contains('₹27,500'));
    expect(answerText(t), contains('గుంటూరు'));
    expect(r.tts.spoken.single.$2, 'te');
    expect(r.tts.spoken.single.$1, contains('ఇరవై ఏడు వేల ఐదు వందల రూపాయలు'));
    expect(r.tts.spoken.single.$1, isNot(contains('27')));
    await tapKey(t, 'va-open-details');
    expect(r.here(), '/mandis/mandi/1?crop=red_chilli&variety=Red');
  });

  group('local parser first, server only when unsure', () {
    testWidgets('confident local result -> answered without calling the server', (t) async {
      final r = Rig();
      await r.start(t);
      await openSheet(t);
      await type(t, 'Where should I sell 40 quintals of chilli?');
      expect(r.intent.calls, isEmpty);
      expect(chip(t, 'va-chip-qty'), '40 q');
      expect(answerText(t), contains(formatRupees(bestFor(40).breakdown.net)));
    });

    testWidgets('unsure local result -> server asked ("Thinking…" while waiting), its slots used', (t) async {
      final r = Rig();
      const said = 'naa 50 quintal mirchi ki manchi market';
      r.intent.replies[said] = gem(VoiceIntent.whereToSell, crop: 'red_chilli', q: 50);
      r.intent.delay = const Duration(seconds: 2);
      await r.start(t);
      await openSheet(t);
      await tapKey(t, 'va-type-instead');
      await t.enterText(find.byKey(const Key('va-type-field')), said);
      await t.tap(find.byKey(const Key('va-type-send')));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const Key('va-thinking')), findsOneWidget);
      expect(find.text('Thinking…'), findsOneWidget);
      await t.pump(const Duration(seconds: 2));
      await t.pumpAndSettle();
      expect(r.intent.calls, [said]);
      expect(chip(t, 'va-chip-qty'), '50 q');
      expect(answerText(t), contains(formatRupees(bestFor(50).breakdown.net)));
    });

    testWidgets('server slower than 4 s -> the local result is used', (t) async {
      final r = Rig();
      const said = 'where to sell chilli';
      r.intent.replies[said] = gem(VoiceIntent.whereToSell, crop: 'red_chilli', q: 70);
      r.intent.delay = const Duration(seconds: 10);
      await r.start(t);
      await openSheet(t);
      await tapKey(t, 'va-type-instead');
      await t.enterText(find.byKey(const Key('va-type-field')), said);
      await t.tap(find.byKey(const Key('va-type-send')));
      await t.pump(const Duration(seconds: 3));
      expect(find.byKey(const Key('va-thinking')), findsOneWidget);
      await t.pump(const Duration(milliseconds: 1100)); // past 4 s
      await t.pumpAndSettle();
      expect(r.intent.calls, [said]);
      expect(answerText(t), 'How many quintals?', reason: "local result (crop, no quantity), not the server's 70 q");
      await t.pump(const Duration(seconds: 7)); // let the slow fake finish
    });
  });

  testWidgets('no Telugu voice: Telugu text is never read by an English voice; settings button; re-check on resume',
      (t) async {
    final r = Rig()..tts.te = false;
    await r.start(t, lang: 'en'); // English app, Telugu question
    await openSheet(t);
    await type(t, 'naku enta baki raavali');
    expect(answerText(t), contains('మీకు'), reason: 'answer in Telugu');
    expect(find.byKey(const Key('va-tts-hint')), findsOneWidget);
    expect(find.byKey(const Key('va-replay')), findsNothing);
    expect(r.tts.spoken, isEmpty, reason: 'English voice must not read Telugu text');

    await tapKey(t, 'va-tts-settings');
    expect(r.tts.settingsOpened, 1);

    // farmer adds the Telugu voice and comes back
    r.tts.te = true;
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('va-tts-hint')), findsNothing);
    expect(r.tts.spoken.single.$2, 'te');
    expect(r.tts.spoken.single.$1, isNot(contains('₹')), reason: 'numbers spoken as Telugu words');
  });

  group('answer language follows the question', () {
    testWidgets('Telugu question + English app setting -> Telugu answer and Telugu voice', (t) async {
      final r = Rig();
      await r.start(t, lang: 'en');
      await openSheet(t);
      await type(t, 'గుంటూరులో మిర్చి ధర ఎంత?');
      expect(answerText(t), contains('గుంటూరు మార్కెట్‌లో'), reason: 'Telugu mandi name');
      expect(answerText(t), contains('₹27,500'), reason: 'digits on screen');
      expect(r.tts.spoken.last.$2, 'te');
      expect(r.tts.spoken.last.$1, contains('ఇరవై ఏడు వేల ఐదు వందల'));
    });

    testWidgets('romanised Telugu + English app -> Telugu; name_te missing -> English name', (t) async {
      final r = Rig();
      await r.start(t, lang: 'en');
      await openSheet(t);
      await type(t, 'Warangal lo mirchi dhara enta');
      expect(answerText(t), contains('Warangal మార్కెట్‌లో'));
      expect(r.tts.spoken.last.$2, 'te');
    });

    testWidgets('English question + Telugu-profile farmer who chose Auto -> English', (t) async {
      final r = Rig();
      await r.start(t, lang: 'te');
      await openSheet(t);
      await tapKey(t, 'va-answer-auto');
      await type(t, 'What is the chilli price at Guntur?');
      expect(answerText(t), startsWith('Red chilli'));
      expect(answerText(t), contains('Guntur'));
      expect(r.tts.spoken.last.$2, 'en');
    });

    testWidgets('Telugu profile defaults to Telugu answers, even for English questions', (t) async {
      final r = Rig();
      await r.start(t, lang: 'te');
      await openSheet(t);
      await type(t, 'What is the chilli price at Guntur?');
      expect(answerText(t), contains('గుంటూరు'));
    });

    testWidgets('toggle overrides, re-answers the shown answer, and is remembered per user', (t) async {
      final r = Rig();
      await r.start(t, lang: 'en');
      await openSheet(t);
      await type(t, 'What is the chilli price at Guntur?');
      expect(answerText(t), startsWith('Red chilli'));
      await tapKey(t, 'va-answer-te');
      expect(answerText(t), contains('గుంటూరు'), reason: 'same answer rebuilt in Telugu');
      expect(r.intent.calls, isEmpty);
      await tapKey(t, 'va-close');
      await openSheet(t);
      await type(t, 'What is the chilli price at Guntur?');
      expect(answerText(t), contains('గుంటూరు'), reason: 'choice remembered');
      expect(r.c.read(sharedPrefsProvider).getString(answerLangKey('u1')), 'te');
    });

    testWidgets('a follow-up reply ("50") keeps the question language', (t) async {
      final r = Rig();
      await r.start(t, lang: 'en');
      await openSheet(t);
      await type(t, 'mirchi ekkada ammali');
      expect(answerText(t), 'ఎన్ని క్వింటాళ్ళు?');
      await type(t, '50');
      expect(answerText(t), contains('50 క్వింటాళ్ళ'));
    });
  });

  testWidgets('"oka lorry load" -> asks how many quintals (not 1 q), also when the server says 1', (t) async {
    final r = Rig();
    await r.start(t, lang: 'te');
    r.intent.replies['oka lorry load mirchi ekkada ammali'] = gem(VoiceIntent.whereToSell, crop: 'red_chilli', q: 1);
    await openSheet(t);
    await type(t, 'oka lorry load mirchi ekkada ammali');
    expect(answerText(t), 'ఎన్ని క్వింటాళ్ళు?');
  });

  testWidgets('mic permission denied -> clear message, typing still works', (t) async {
    final r = Rig()..speech.result = SttStart.denied;
    await r.start(t);
    await openSheet(t);
    await tapKey(t, 'va-mic');
    expect(find.byKey(const Key('va-problem-micDenied')), findsOneWidget);
    expect(find.byKey(const Key('va-type-field')), findsOneWidget);
    await type(t, 'help');
    expect(answerText(t), contains('You can ask'));
  });

  testWidgets('nothing heard / speech network error', (t) async {
    final r = Rig();
    await r.start(t);
    await openSheet(t);
    await tapKey(t, 'va-mic');
    await r.speech.stop();
    await t.pumpAndSettle();
    expect(find.byKey(const Key('va-problem-noSpeech')), findsOneWidget);
    await tapKey(t, 'va-mic');
    r.speech.fail(SttError.network);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('va-problem-offlineSpeech')), findsOneWidget);
  });

  testWidgets('offline: says so, no server call, answers from saved data (marked)', (t) async {
    final r = Rig();
    await r.start(t);
    await openSheet(t);
    await type(t, 'Guntur lo mirchi rate entha');
    expect(answerText(t), contains('₹27,500'));
    expect(find.byKey(const Key('va-offline-data')), findsNothing);
    await tapKey(t, 'va-close');

    r.prices.failWith = const SocketException('offline');
    r.c.read(sessionProvider.notifier).markOffline();
    await t.pumpAndSettle();
    final before = r.intent.calls.length;
    await openSheet(t);
    expect(find.byKey(const Key('va-offline-speech')), findsOneWidget);
    expect(find.byKey(const Key('va-type-field')), findsOneWidget);
    await type(t, 'Guntur lo mirchi rate entha');
    expect(r.intent.calls.length, before, reason: 'offline: local parser only');
    expect(answerText(t), contains('₹27,500'));
    expect(find.byKey(const Key('va-offline-data')), findsOneWidget);
  });

  group('"Open details" routing per intent', () {
    final cases = <(String, VoiceQuery, String)>[
      ('offer', gem(VoiceIntent.checkOffer, crop: 'red_chilli', mandi: 'Guntur', offer: 26500, q: 40), Routes.checkOffer),
      ('wait', gem(VoiceIntent.sellOrWait, crop: 'red_chilli', mandi: 'Guntur'),
          '/mandis/mandi/1?crop=red_chilli&variety=Red&forecast=1'),
      ('dues', gem(VoiceIntent.myDues), Routes.sales),
      ('price', gem(VoiceIntent.priceAtMandi, crop: 'red_chilli', mandi: 'Warangal'), '/mandis/mandi/2?crop=red_chilli&variety=Red'),
    ];
    for (final (name, q, route) in cases) {
      testWidgets(name, (t) async {
        final r = Rig();
        // the quantity must be said with its unit, or it is dropped
        final said = name == 'offer' ? 'offer for 40 quintals' : name;
        r.intent.replies[said] = q;
        r.sales.rows['s1'] = Sale(
          id: 's1', userId: 'u1', createdAt: now, updatedAt: now, saleDate: DateTime(2026, 12, 1), crop: 'red_chilli',
          quantityQ: 10, finalPrice: 27000, netReceived: 270000, stage: SaleStage.sold, amountPaid: 70000,
          paymentStatus: PaymentStatus.partial, dueDate: DateTime(2026, 12, 4), synced: true,
        );
        await r.start(t);
        await openSheet(t);
        await type(t, said);
        if (name == 'dues') expect(answerText(t), contains('₹2,00,000'));
        if (name == 'offer') expect(answerText(t), contains('₹1,000 less per quintal'));
        if (name == 'wait') expect(find.byKey(const Key('va-disclaimer')), findsOneWidget);
        await tapKey(t, 'va-open-details');
        expect(r.here(), route);
        if (name == 'offer') {
          expect(t.widget<TextField>(find.byKey(const Key('offer-price'))).controller!.text, '26500');
          expect(t.widget<TextField>(find.byKey(const Key('offer-qty'))).controller!.text, '40');
        }
      });
    }

    testWidgets('open_screen goes straight there; help has no button', (t) async {
      final r = Rig();
      r.intent.replies['open pooling'] = gem(VoiceIntent.openScreen, screen: VoiceScreen.pooling);
      r.intent.replies['help'] = gem(VoiceIntent.help);
      await r.start(t);
      await openSheet(t);
      await type(t, 'help');
      expect(find.byKey(const Key('va-open-details')), findsNothing);
      await type(t, 'open pooling');
      await t.pumpAndSettle();
      expect(r.here(), Routes.pooling);
    });
  });

  testWidgets('mic on Compare and Mandis too; speech language switch', (t) async {
    final r = Rig();
    await r.start(t, lang: 'te');
    for (final path in [Routes.compare, Routes.mandis]) {
      r.c.read(routerProvider).go(path);
      await t.pumpAndSettle();
      expect(find.byKey(const Key('voice-mic')), findsOneWidget, reason: path);
    }
    await openSheet(t);
    await tapKey(t, 'va-mic');
    expect(r.speech.locales.last, 'te_IN');
    await r.speech.stop();
    await t.pumpAndSettle();
    await tapKey(t, 'va-stt-en');
    await tapKey(t, 'va-mic');
    expect(r.speech.locales.last, 'en_IN');
  });

  group('360dp', () {
    setUpAll(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      await loadAppFonts();
    });
    for (final lang in ['en', 'te']) {
      testWidgets('sheet with chips, answer, hint fits at 360dp ($lang)', (t) async {
        final r = Rig()..tts.te = false;
        r.intent.replies['offer'] =
            gem(VoiceIntent.checkOffer, crop: 'red_chilli', mandi: 'Guntur', offer: 26500, q: 40);
        await r.start(t, lang: lang);
        await t.binding.setSurfaceSize(const Size(360, 740));
        await t.pumpAndSettle();
        await openSheet(t);
        expect(t.takeException(), isNull, reason: 'idle sheet');
        await tapKey(t, 'va-mic');
        r.speech.partial('Trader is offering 26500 for my chilli at Guntur');
        await t.pump();
        expect(t.takeException(), isNull, reason: 'listening');
        await r.speech.stop();
        await t.pumpAndSettle();
        await type(t, 'offer');
        expect(find.byKey(const Key('va-answer')), findsOneWidget);
        expect(t.takeException(), isNull, reason: 'answer');
        await tapKey(t, 'va-chip-intent');
        expect(t.takeException(), isNull, reason: 'intent picker');
      });
    }
  });
}
