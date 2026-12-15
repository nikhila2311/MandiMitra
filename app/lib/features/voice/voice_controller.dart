/// Voice assistant state: listen -> understand (server, else local parser) ->
/// answer from app data -> speak. One controller for the open sheet.
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show Locale;

import '../../core/locale.dart';
import '../../l10n/app_localizations.dart';
import '../auth/session.dart';
import '../compare/compare_logic.dart';
import '../compare/compare_providers.dart';
import '../forecast/forecast_logic.dart';
import '../forecast/forecast_repository.dart';
import '../pooling/pooling_providers.dart' show clockProvider, mandisProvider;
import '../prices/price_models.dart';
import '../prices/price_providers.dart';
import '../sales/check_offer_screen.dart' show kOfferMandiRadiusKm;
import '../sales/sale.dart';
import '../sales/sales_store.dart';
import 'local_parser.dart';
import 'telugu_numbers.dart';
import 'voice_answer.dart';
import 'voice_models.dart';
import 'voice_services.dart';

// ------------------------------------------------------------------ data over the app's providers

class ProviderVoiceData implements VoiceData {
  ProviderVoiceData(this.ref);
  final Ref ref;

  @override
  DateTime now() => ref.read(clockProvider)();

  @override
  List<String> get profileCrops => ref.read(sessionProvider).profile?.crops ?? const [];

  @override
  Future<List<VoiceMandi>> mandis() async {
    try {
      return [for (final m in await ref.read(mandisProvider.future)) VoiceMandi(m.id, m.name, district: m.district, nameTe: m.nameTe)];
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<List<String>> varieties(String crop) async {
    try {
      final v = await ref.read(varietiesProvider((crop: crop, radiusKm: kCompareVarietyRadiusKm)).future);
      return [for (final x in v.value) x.variety];
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<String?> defaultVariety(String crop) async {
    try {
      return await ref.read(compareVarietyProvider(crop).future);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<VoiceCompare> compare({required String crop, required String? variety, required double quantityQ}) async {
    final o = await ref.read(compareOriginProvider.future);
    if (o == null) return const VoiceCompare(problem: CompareProblem.noLocation);
    if (variety == null) return const VoiceCompare(problem: CompareProblem.noVariety);
    final radius = ref.read(compareRadiusProvider);
    final data = await ref.read(compareDataProvider((crop: crop, variety: variety, lat: o.$1, lng: o.$2, radiusKm: radius)).future);
    final vehicles = await ref.read(vehicleTypesProvider.future);
    final defaults = await ref.read(costDefaultsProvider(crop).future);
    final settings = ref.read(compareSettingsProvider);
    final transport = settings.transport(vehicles.value);
    if (transport == null ||
        (transport is SharedTruck && transport.totalLoadQ != null && transport.totalLoadQ! + 1e-9 < quantityQ)) {
      return VoiceCompare(variety: variety, problem: CompareProblem.noTransport);
    }
    // same quote rule as the Compare tab
    final quotes = {
      for (final e in ref.read(compareQuotesProvider).entries)
        if (e.value.totalLoadQ == null || e.value.totalLoadQ! + 1e-9 >= quantityQ) e.key: e.value,
    };
    return VoiceCompare(
      variety: variety,
      comparison: compareMandis(data.value.candidates,
          quantityQ: quantityQ,
          costs: settings.costs(defaults.value),
          transport: transport,
          noRecent: data.value.noRecent,
          quotes: quotes),
      fromCache: data.fromCache || vehicles.fromCache || defaults.fromCache,
    );
  }

  @override
  Future<Cached<List<PriceRow>>> nearbyPrices(String crop, String? variety) =>
      ref.read(nearbyPricesProvider((crop: crop, variety: variety, radiusKm: kOfferMandiRadiusKm)).future);

  @override
  Future<Cached<List<PriceRow>>> mandiLatest(int mandiId) => ref.read(mandiLatestProvider(mandiId).future);

  @override
  Future<Cached<ForecastBundle>> forecast({required int mandiId, required String crop, required String variety}) =>
      ref.read(forecastProvider((mandiId: mandiId, crop: crop, variety: variety)).future);

  @override
  HoldingCosts holdingCosts(String crop) => ref.read(holdingCostsProvider(crop));

  @override
  Future<List<Sale>> sales() async {
    if (!ref.read(sessionProvider).offline) {
      try {
        await ref.read(salesProvider.notifier).sync().timeout(const Duration(seconds: 10));
      } catch (_) {/* the phone's copy */}
    }
    return ref.read(salesProvider).sales;
  }
}

final voiceDataProvider = Provider<VoiceData>((ref) => ProviderVoiceData(ref));

// ------------------------------------------------------------------ state

enum VoicePhase { idle, listening, thinking, answered, error }

enum VoiceProblem { micDenied, sttUnavailable, noSpeech, offlineSpeech, failed }

class VoiceState {
  const VoiceState({
    this.phase = VoicePhase.idle,
    this.heard = '',
    this.answer,
    this.followUps = 0,
    this.problem,
    this.speaking = false,
    this.ttsMissing = false,
    this.sttLang = 'te',
    this.answerLang = 'te',
    this.answerPref,
  });

  final VoicePhase phase;

  /// Live / last transcript (or the typed text).
  final String heard;
  final VoiceAnswer? answer;
  final int followUps;
  final VoiceProblem? problem;
  final bool speaking;

  /// The answer language has no TTS voice on this phone.
  final bool ttsMissing;

  /// Speech-to-text language ('te' -> te-IN, 'en' -> en-IN).
  final String sttLang;

  /// Language of the current answer (text and voice): the question's language
  /// unless [answerPref] overrides it.
  final String answerLang;

  /// "Answer in" toggle: 'te' / 'en', or null = same language as the question.
  final String? answerPref;

  VoiceQuery? get query => answer?.query;

  VoiceState copyWith({
    VoicePhase? phase,
    String? heard,
    VoiceAnswer? answer,
    bool clearAnswer = false,
    int? followUps,
    VoiceProblem? problem,
    bool clearProblem = false,
    bool? speaking,
    bool? ttsMissing,
    String? sttLang,
    String? answerLang,
    String? answerPref,
    bool clearAnswerPref = false,
  }) =>
      VoiceState(
        phase: phase ?? this.phase,
        heard: heard ?? this.heard,
        answer: clearAnswer ? null : (answer ?? this.answer),
        followUps: followUps ?? this.followUps,
        problem: clearProblem ? null : (problem ?? this.problem),
        speaking: speaking ?? this.speaking,
        ttsMissing: ttsMissing ?? this.ttsMissing,
        sttLang: sttLang ?? this.sttLang,
        answerLang: answerLang ?? this.answerLang,
        answerPref: clearAnswerPref ? null : (answerPref ?? this.answerPref),
      );
}

/// SharedPreferences key (per user) of the "Answer in" toggle: 'te' | 'en' | 'auto'.
String answerLangKey(String? uid) => 'voice_answer_lang:${uid ?? '-'}';

class VoiceController extends Notifier<VoiceState> {
  String get _appLang => ref.read(localeProvider).languageCode;
  String get _profileLang => ref.read(sessionProvider).profile?.language ?? _appLang;
  AppLocalizations _l(String lang) => lookupAppLocalizations(Locale(lang));
  SpeechInput get _stt => ref.read(speechInputProvider);
  VoiceTts get _tts => ref.read(voiceTtsProvider);
  int _run = 0; // drops results of a request the user has replaced

  @override
  VoiceState build() {
    // read now: providers can't be read inside onDispose
    final tts = _tts, stt = _stt;
    ref.onDispose(() {
      _run++;
      unawaited(tts.stop());
      unawaited(stt.cancel());
    });
    final stored = ref.read(sharedPrefsProvider).getString(answerLangKey(ref.read(sessionProvider).userId));
    // default: Telugu for farmers whose profile is in Telugu, else follow the question
    final pref = switch (stored) {
      'te' || 'en' => stored,
      'auto' => null,
      _ => _profileLang == 'te' ? 'te' : null,
    };
    final lang = pref ?? (_appLang == 'te' ? 'te' : 'en');
    return VoiceState(sttLang: lang, answerLang: lang, answerPref: pref);
  }

  void setSttLang(String lang) => state = state.copyWith(sttLang: lang);

  /// "Answer in" toggle (null = same as the question), remembered per user. A shown
  /// answer is rebuilt in the new language (from the data, no model call).
  Future<void> setAnswerPref(String? lang) async {
    state = lang == null ? state.copyWith(clearAnswerPref: true) : state.copyWith(answerPref: lang);
    await ref.read(sharedPrefsProvider).setString(answerLangKey(ref.read(sessionProvider).userId), lang ?? 'auto');
    final a = state.answer;
    if (lang != null && lang != state.answerLang && a != null && state.phase == VoicePhase.answered) {
      state = state.copyWith(answerLang: lang);
      await edit(a.query);
    }
  }

  /// Answer language for [text]: the toggle, else the question's language, else
  /// the profile's language (Telugu farmers get Telugu).
  String answerLangFor(String text) =>
      state.answerPref ?? detectLanguage(text) ?? (_profileLang == 'te' ? 'te' : _appLang);

  bool get _offline => ref.read(sessionProvider).offline;

  Future<void> startListening() async {
    await _tts.stop();
    final keepFollowUp = state.answer?.isQuestion ?? false;
    state = state.copyWith(
      phase: VoicePhase.listening,
      heard: '',
      clearProblem: true,
      speaking: false,
      clearAnswer: !keepFollowUp,
      followUps: keepFollowUp ? null : 0,
    );
    final run = ++_run;
    var got = '';
    var handled = false;
    void finish() {
      if (handled || run != _run) return;
      handled = true;
      if (got.trim().isEmpty) {
        state = state.copyWith(phase: VoicePhase.error, problem: _offline ? VoiceProblem.offlineSpeech : VoiceProblem.noSpeech);
      } else {
        unawaited(submit(got));
      }
    }

    final r = await _stt.start(
      localeId: state.sttLang == 'te' ? 'te_IN' : 'en_IN',
      onResult: (words, isFinal) {
        if (run != _run) return;
        got = words;
        state = state.copyWith(heard: words);
        if (isFinal) finish();
      },
      onError: (e) {
        if (run != _run || handled) return;
        handled = true;
        state = state.copyWith(
          phase: VoicePhase.error,
          problem: e == SttError.network || _offline ? VoiceProblem.offlineSpeech : VoiceProblem.noSpeech,
        );
      },
      onDone: finish,
    );
    if (run != _run) return;
    if (r != SttStart.ok) {
      handled = true;
      state = state.copyWith(
          phase: VoicePhase.error,
          problem: r == SttStart.denied ? VoiceProblem.micDenied : VoiceProblem.sttUnavailable);
    }
  }

  Future<void> stopListening() async {
    await _stt.stop(); // the recogniser then delivers the final result (-> submit)
  }

  /// A typed or spoken question (or the reply to a follow-up question).
  Future<void> submit(String text) async {
    final t = text.trim();
    if (t.isEmpty) return;
    final input = t.length > kMaxTranscript ? t.substring(0, kMaxTranscript) : t;
    final run = ++_run;
    final prev = state.answer;
    final isReply = prev != null && prev.isQuestion && prev.ask != VoiceAsk.again;
    // a reply ("50") keeps the language of the question it answers
    final lang = isReply ? state.answerLang : answerLangFor(input);
    state = state.copyWith(phase: VoicePhase.thinking, heard: input, clearProblem: true, answerLang: lang);
    try {
      final data = ref.read(voiceDataProvider);
      final names = [for (final m in await data.mandis()) m.name];
      VoiceQuery q;
      var followUps = 0;
      if (isReply) {
        // reply to "How many quintals?" etc.: fill just the missing slots
        q = parseFollowUp(input, prev.query, mandiNames: names);
        followUps = state.followUps + 1;
      } else {
        q = await _understand(input, names, lang);
        if (prev != null && prev.ask == VoiceAsk.again) followUps = state.followUps + 1;
      }
      if (run != _run) return;
      var a = await answerVoice(q, data, _l(lang), followUps: followUps);
      if (run != _run) return;
      // offline: whatever data the answer used is the phone's saved copy
      if (_offline && !a.isQuestion && !a.offline && a.query.intent != VoiceIntent.help) a = a.markedOffline();
      state = state.copyWith(phase: VoicePhase.answered, answer: a, followUps: followUps);
      unawaited(speak());
    } catch (_) {
      if (run != _run) return;
      state = state.copyWith(phase: VoicePhase.error, problem: VoiceProblem.failed);
    }
  }

  /// Local parser first: a clear intent with its slots is answered at once. Only
  /// when it is unsure (and online) is voice-intent asked, for at most
  /// [kVoiceIntentTimeout]; on failure/timeout the local result is used.
  Future<VoiceQuery> _understand(String text, List<String> names, String lang) async {
    final local = parseLocally(text, mandiNames: names);
    final crops = ref.read(sessionProvider).profile?.crops ?? const <String>[];
    if (_offline || isConfidentLocally(local, crops)) return local;
    VoiceQuery? server;
    try {
      server = await ref
          .read(voiceIntentRepositoryProvider)
          .understand(transcript: text, language: lang, crops: crops)
          .timeout(kVoiceIntentTimeout);
    } catch (_) {
      server = null; // timeout / error -> local result
    }
    if (server == null || server.intent == VoiceIntent.unknown || server.confidence < kMinConfidence) {
      return local.intent == VoiceIntent.unknown && server != null ? _unitChecked(server, text) : local;
    }
    // numbers the model missed but the words clearly say (same intent only)
    return _unitChecked(server.intent == local.intent ? server.fillFrom(local) : server, text);
  }

  /// A quantity only counts when the words name a unit (quintal / tonne): "oka lorry
  /// load" must make the assistant ask "How many quintals?", not guess.
  static VoiceQuery _unitChecked(VoiceQuery q, String text) {
    if (q.quantityQ == null || (hasQuantityUnit(text) && !mentionsLoad(text))) return q;
    return VoiceQuery(
      intent: q.intent, crop: q.crop, variety: q.variety, mandi: q.mandi, offerPrice: q.offerPrice,
      horizonDays: q.horizonDays, screen: q.screen, confidence: q.confidence, source: q.source,
    );
  }

  /// Chips edited by the farmer: answer again from the data (no model call).
  Future<void> edit(VoiceQuery q) async {
    final run = ++_run;
    await _tts.stop();
    state = state.copyWith(phase: VoicePhase.thinking, speaking: false);
    try {
      var a = await answerVoice(q, ref.read(voiceDataProvider), _l(state.answerLang), followUps: state.followUps);
      if (run != _run) return;
      if (_offline && !a.isQuestion && !a.offline && a.query.intent != VoiceIntent.help) a = a.markedOffline();
      state = state.copyWith(phase: VoicePhase.answered, answer: a);
      unawaited(speak());
    } catch (_) {
      if (run != _run) return;
      state = state.copyWith(phase: VoicePhase.error, problem: VoiceProblem.failed);
    }
  }

  /// Speaks the current answer with a voice of its language (Telugu numbers as
  /// words). Telugu text is NEVER read by an English voice: no Telugu voice ->
  /// text only + the "add Telugu voice" message.
  Future<void> speak() async {
    final a = state.answer;
    if (a == null) return;
    final lang = containsTelugu(a.text) ? 'te' : state.answerLang;
    if (!await _tts.available(lang)) {
      state = state.copyWith(ttsMissing: true, speaking: false);
      return;
    }
    state = state.copyWith(speaking: true, ttsMissing: false);
    try {
      await _tts.speak(speakable(a.text, lang), lang);
    } catch (_) {/* text stays on screen */}
    if (ref.mounted) state = state.copyWith(speaking: false);
  }

  Future<void> stopSpeaking() async {
    await _tts.stop();
    state = state.copyWith(speaking: false);
  }

  /// Opens the phone's text-to-speech settings (to add the Telugu voice).
  Future<void> openTtsSettings() => _tts.openSettings();

  /// Back in the app (e.g. after adding the voice): check again and speak if it's there now.
  Future<void> recheckTts() async {
    final a = state.answer;
    if (!state.ttsMissing || a == null) return;
    final lang = containsTelugu(a.text) ? 'te' : state.answerLang;
    if (await _tts.available(lang)) {
      state = state.copyWith(ttsMissing: false);
      await speak();
    }
  }
}

final voiceControllerProvider =
    NotifierProvider.autoDispose<VoiceController, VoiceState>(VoiceController.new);
