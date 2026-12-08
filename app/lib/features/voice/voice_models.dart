/// Module 10: what the voice assistant understood (from the voice-intent Edge
/// Function or the local parser). The model only fills these slots; every number
/// in an answer comes from the app's own data.
library;

import '../../core/crops.dart' show kCrops;

enum VoiceIntent {
  whereToSell('where_to_sell'),
  priceAtMandi('price_at_mandi'),
  checkOffer('check_offer'),
  sellOrWait('sell_or_wait'),
  myDues('my_dues'),
  openScreen('open_screen'),
  help('help'),
  unknown('unknown');

  const VoiceIntent(this.wire);
  final String wire;

  static VoiceIntent fromWire(Object? s) =>
      VoiceIntent.values.firstWhere((i) => i.wire == s, orElse: () => VoiceIntent.unknown);
}

/// Screens "open ..." can go to.
enum VoiceScreen { home, compare, mandis, pooling, sales, checkOffer, alerts, settings }

const _screenWire = {
  'home': VoiceScreen.home,
  'compare': VoiceScreen.compare,
  'mandis': VoiceScreen.mandis,
  'pooling': VoiceScreen.pooling,
  'sales': VoiceScreen.sales,
  'check_offer': VoiceScreen.checkOffer,
  'alerts': VoiceScreen.alerts,
  'settings': VoiceScreen.settings,
};

/// Who understood the question.
enum VoiceSource { gemini, local }

const kVoiceHorizons = [1, 3, 5, 7];

/// Below this confidence the app also runs the local parser and keeps the surer one.
const kMinConfidence = 0.5;

class VoiceQuery {
  const VoiceQuery({
    this.intent = VoiceIntent.unknown,
    this.crop,
    this.variety,
    this.quantityQ,
    this.mandi,
    this.offerPrice,
    this.horizonDays,
    this.screen,
    this.confidence = 0,
    this.source = VoiceSource.local,
  });

  final VoiceIntent intent;

  /// One of [kCrops] or null.
  final String? crop;
  final String? variety;
  final double? quantityQ;

  /// Mandi name as heard (English letters when possible).
  final String? mandi;
  final double? offerPrice;
  final int? horizonDays;
  final VoiceScreen? screen;
  final double confidence;
  final VoiceSource source;

  /// Response of the voice-intent Edge Function, re-validated here (never trust the wire).
  /// Returns null when the server reported an error / rate limit.
  static VoiceQuery? fromServer(Map<String, dynamic> j) {
    if (j['source'] != 'gemini') return null;
    double? n(Object? v, double lo, double hi) =>
        v is num && v.isFinite && v >= lo && v <= hi ? v.toDouble() : null;
    String? s(Object? v, int max) {
      if (v is! String) return null;
      final t = v.trim();
      return t.isEmpty || t.length > max ? null : t;
    }

    final h = j['horizon_days'];
    return VoiceQuery(
      intent: VoiceIntent.fromWire(j['intent']),
      crop: kCrops.contains(j['crop']) ? j['crop'] as String : null,
      variety: s(j['variety'], 40),
      quantityQ: n(j['quantity_q'], 0.01, 9999),
      mandi: s(j['mandi'], 60),
      offerPrice: n(j['offer_price'], 100, 200000),
      horizonDays: h is num && kVoiceHorizons.contains(h.toInt()) ? h.toInt() : null,
      screen: _screenWire[j['screen']],
      confidence: n(j['confidence'], 0, 1) ?? 0,
      source: VoiceSource.gemini,
    );
  }

  VoiceQuery copyWith({
    VoiceIntent? intent,
    String? crop,
    String? variety,
    double? quantityQ,
    String? mandi,
    double? offerPrice,
    int? horizonDays,
    VoiceScreen? screen,
    bool clearVariety = false,
    bool clearMandi = false,
  }) =>
      VoiceQuery(
        intent: intent ?? this.intent,
        crop: crop ?? this.crop,
        variety: clearVariety ? null : (variety ?? this.variety),
        quantityQ: quantityQ ?? this.quantityQ,
        mandi: clearMandi ? null : (mandi ?? this.mandi),
        offerPrice: offerPrice ?? this.offerPrice,
        horizonDays: horizonDays ?? this.horizonDays,
        screen: screen ?? this.screen,
        confidence: confidence,
        source: source,
      );

  /// Fills only the slots this query is missing from [other] (answers to a follow-up).
  VoiceQuery fillFrom(VoiceQuery other) => VoiceQuery(
        intent: intent == VoiceIntent.unknown ? other.intent : intent,
        crop: crop ?? other.crop,
        variety: variety ?? other.variety,
        quantityQ: quantityQ ?? other.quantityQ,
        mandi: mandi ?? other.mandi,
        offerPrice: offerPrice ?? other.offerPrice,
        horizonDays: horizonDays ?? other.horizonDays,
        screen: screen ?? other.screen,
        confidence: confidence,
        source: source,
      );

  @override
  String toString() =>
      'VoiceQuery(${intent.wire}, crop: $crop, variety: $variety, q: $quantityQ, mandi: $mandi, '
      'offer: $offerPrice, days: $horizonDays, screen: $screen, conf: $confidence, ${source.name})';
}
