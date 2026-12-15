/// Module 10 answer layer: turns an understood question into an answer built
/// from templates and the app's own data/logic (Compare, latest prices,
/// assessOffer, forecasts, My Sales). The language model never supplies a number.
/// Pure apart from [VoiceData] (mocked in tests).
library;

import 'package:intl/intl.dart' show DateFormat;
import '../../core/crops.dart';
import '../../l10n/app_localizations.dart';
import '../compare/compare_logic.dart';
import '../forecast/forecast_card.dart' show headlineLabel, noForecastText;
import '../forecast/forecast_logic.dart';
import '../pooling/pooling_ui.dart' show fmtQ;
import '../prices/price_logic.dart';
import '../prices/price_models.dart';
import '../sales/fair_price.dart' show OfferReference, assessOffer, kReferenceMaxDays, pickReferenceRow;
import '../sales/sale.dart';
import '../sales/sales_widgets.dart' show verdictText;
import 'local_parser.dart' show matchMandi;
import 'voice_models.dart';

/// At most this many follow-up questions, then show what's possible + a button.
const kMaxFollowUps = 2;

// ------------------------------------------------------------------ data the answers read

class VoiceMandi {
  const VoiceMandi(this.id, this.name, {this.district = '', this.nameTe});
  final int id;
  final String name, district;

  /// Telugu-script name (mandis.name_te); null = use [name].
  final String? nameTe;
}

/// Mandi name in the answer's language: Telugu name for Telugu answers, else (or
/// when none) the English name.
typedef MandiNamer = String Function(int id, String english);

enum CompareProblem { noLocation, noVariety, noTransport }

/// The Compare tab's calculation for crop + variety + quantity from the farmer's
/// location with their current transport choice.
class VoiceCompare {
  const VoiceCompare({this.comparison, this.variety, this.problem, this.fromCache = false});
  final Comparison? comparison;
  final String? variety;
  final CompareProblem? problem;
  final bool fromCache;
}

/// Everything the answers may read. Implemented over the app's providers
/// (voice_controller.dart) and by fakes in tests.
abstract class VoiceData {
  DateTime now();
  List<String> get profileCrops;

  /// The cached mandi list (for name matching).
  Future<List<VoiceMandi>> mandis();

  /// Varieties seen near the farmer for [crop], most common first.
  Future<List<String>> varieties(String crop);

  /// Remembered variety for [crop] (Mandis/Compare), else the most common nearby.
  Future<String?> defaultVariety(String crop);

  Future<VoiceCompare> compare({required String crop, required String? variety, required double quantityQ});

  /// Latest prices near the farmer for [crop] (all varieties when null).
  Future<Cached<List<PriceRow>>> nearbyPrices(String crop, String? variety);

  /// Latest prices at one mandi (all crops).
  Future<Cached<List<PriceRow>>> mandiLatest(int mandiId);

  Future<Cached<ForecastBundle>> forecast({required int mandiId, required String crop, required String variety});

  HoldingCosts holdingCosts(String crop);

  /// My Sales ledger (synced first when online; else as saved on the phone).
  Future<List<Sale>> sales();
}

// ------------------------------------------------------------------ answer

/// What to ask when a slot is missing.
enum VoiceAsk { crop, quantity, offerPrice, again }

/// Where "Open details" goes (the exact screen, prefilled).
sealed class VoiceTarget {
  const VoiceTarget();
}

class CompareTarget extends VoiceTarget {
  const CompareTarget({required this.crop, this.variety, this.quantityQ});
  final String crop;
  final String? variety;
  final double? quantityQ;
}

class MandiTarget extends VoiceTarget {
  const MandiTarget({required this.mandiId, required this.crop, this.variety, this.forecast = false});
  final int mandiId;
  final String crop;
  final String? variety;
  final bool forecast;
}

class CheckOfferTarget extends VoiceTarget {
  const CheckOfferTarget({this.crop, this.variety, this.mandi, this.quantityQ, this.offer});
  final String? crop, variety;
  final VoiceMandi? mandi;
  final double? quantityQ, offer;
}

class ScreenTarget extends VoiceTarget {
  const ScreenTarget(this.screen);
  final VoiceScreen screen;
}

class VoiceAnswer {
  const VoiceAnswer({
    required this.query,
    required this.text,
    this.disclaimer,
    this.ask,
    this.target,
    this.offline = false,
    this.navigateNow = false,
  });

  VoiceAnswer markedOffline() => VoiceAnswer(
      query: query, text: text, disclaimer: disclaimer, ask: ask, target: target, offline: true, navigateNow: navigateNow);

  /// The query with every slot that was resolved (crop from profile, variety, mandi).
  final VoiceQuery query;

  /// Shown on screen with digits; spoken via speakable().
  final String text;
  final String? disclaimer;

  /// Non-null = this is a follow-up question.
  final VoiceAsk? ask;
  final VoiceTarget? target;

  /// Some data came from the phone's saved copy.
  final bool offline;

  /// "open ..." requests: go straight to the screen.
  final bool navigateNow;

  bool get isQuestion => ask != null;
}

String _when(AppLocalizations l, DateTime date, DateTime now) {
  // "yesterday" only when the price date really is yesterday
  return switch (daysOld(date, now)) {
    0 => l.vaWhenToday,
    1 => l.vaWhenYesterday,
    2 => l.vaWhenDayBefore,
    _ => l.vaWhenOnDate(date.day, DateFormat('d MMM').format(date)),
  };
}

String screenName(AppLocalizations l, VoiceScreen s) => switch (s) {
      VoiceScreen.home => l.navHome,
      VoiceScreen.compare => l.navCompare,
      VoiceScreen.mandis => l.navMandis,
      VoiceScreen.pooling => l.navPooling,
      VoiceScreen.sales => l.navMySales,
      VoiceScreen.checkOffer => l.checkOfferTitle,
      VoiceScreen.alerts => l.alertsTitle,
      VoiceScreen.settings => l.settingsTitle,
    };

/// Builds the answer (or the next follow-up question) for [q].
/// [followUps] = questions already asked for this request.
Future<VoiceAnswer> answerVoice(VoiceQuery q, VoiceData data, AppLocalizations l, {int followUps = 0}) async {
  final canAsk = followUps < kMaxFollowUps;
  final teNames = l.localeName == 'te'
      ? {for (final m in await data.mandis()) if (m.nameTe != null && m.nameTe!.trim().isNotEmpty) m.id: m.nameTe!}
      : const <int, String>{};
  String mn(int id, String english) => teNames[id] ?? english;

  VoiceAnswer ask(VoiceAsk a, VoiceQuery query, VoiceTarget fallback) => canAsk
      ? VoiceAnswer(
          query: query,
          ask: a,
          text: switch (a) {
            VoiceAsk.crop => l.vaAskCrop,
            VoiceAsk.quantity => l.vaAskQuantity,
            VoiceAsk.offerPrice => l.vaAskOffer,
            VoiceAsk.again => l.vaAskAgain,
          })
      : VoiceAnswer(query: query, text: l.vaGiveUp, target: fallback);

  switch (q.intent) {
    case VoiceIntent.unknown:
      return canAsk
          ? VoiceAnswer(query: q, ask: VoiceAsk.again, text: '${l.vaAskAgain} ${l.vaExample}')
          : VoiceAnswer(query: q, text: l.vaHelp);
    case VoiceIntent.help:
      return VoiceAnswer(query: q, text: l.vaHelp);
    case VoiceIntent.openScreen:
      final s = q.screen;
      if (s == null) return ask(VoiceAsk.again, q, const ScreenTarget(VoiceScreen.home));
      return VoiceAnswer(query: q, text: l.vaOpening(screenName(l, s)), target: ScreenTarget(s), navigateNow: true);
    case VoiceIntent.myDues:
      return await _dues(q, data, l);
    case VoiceIntent.whereToSell:
    case VoiceIntent.priceAtMandi:
    case VoiceIntent.checkOffer:
    case VoiceIntent.sellOrWait:
      break;
  }

  // crop: said, else the only crop in the profile, else ask
  final crop = q.crop ?? (data.profileCrops.length == 1 ? data.profileCrops.first : null);
  final fallback = switch (q.intent) {
    VoiceIntent.checkOffer => CheckOfferTarget(crop: crop, quantityQ: q.quantityQ, offer: q.offerPrice),
    VoiceIntent.priceAtMandi || VoiceIntent.sellOrWait => const ScreenTarget(VoiceScreen.mandis),
    _ => crop == null ? const ScreenTarget(VoiceScreen.compare) : CompareTarget(crop: crop, quantityQ: q.quantityQ),
  };
  if (crop == null) return ask(VoiceAsk.crop, q, fallback);
  var query = q.copyWith(crop: crop);

  // a variety only counts if it's one we have prices for
  String? variety;
  if (q.variety != null) {
    final vs = await data.varieties(crop);
    variety = vs.where((v) => v.toLowerCase() == q.variety!.toLowerCase()).firstOrNull;
  }
  query = variety == null ? query.copyWith(clearVariety: true) : query.copyWith(variety: variety);

  switch (q.intent) {
    case VoiceIntent.whereToSell:
      if (query.quantityQ == null) return ask(VoiceAsk.quantity, query, CompareTarget(crop: crop, variety: variety));
      return _where(query, data, l, mn);
    case VoiceIntent.checkOffer:
      if (query.offerPrice == null) {
        return ask(VoiceAsk.offerPrice, query,
            CheckOfferTarget(crop: crop, variety: variety, quantityQ: query.quantityQ));
      }
      return _offer(query, data, l, mn);
    case VoiceIntent.priceAtMandi:
      return _price(query, data, l, mn);
    case VoiceIntent.sellOrWait:
      return _wait(query, data, l, mn);
    default:
      throw StateError('unreachable');
  }
}

// ------------------------------------------------------------------ intents

Future<VoiceAnswer> _where(VoiceQuery q, VoiceData data, AppLocalizations l, MandiNamer mn) async {
  final crop = q.crop!, qty = q.quantityQ!;
  final variety = q.variety ?? await data.defaultVariety(crop);
  final target = CompareTarget(crop: crop, variety: variety, quantityQ: qty);
  final r = await data.compare(crop: crop, variety: variety, quantityQ: qty);
  final resolved = variety == null ? q : q.copyWith(variety: variety);
  switch (r.problem) {
    case CompareProblem.noLocation:
      return VoiceAnswer(query: resolved, text: l.vaNeedLocation, target: const ScreenTarget(VoiceScreen.settings));
    case CompareProblem.noVariety:
      return VoiceAnswer(query: resolved, text: l.vaWhereNone(cropLabel(l, crop)), target: target);
    case CompareProblem.noTransport:
      return VoiceAnswer(query: resolved, text: l.vaNoTransport, target: target);
    case null:
      break;
  }
  final best = r.comparison?.best, nearest = r.comparison?.nearest;
  if (best == null) {
    return VoiceAnswer(query: resolved, text: l.vaWhereNone(cropLabel(l, crop)), target: target, offline: r.fromCache);
  }
  final v = r.variety ?? variety ?? best.candidate.variety;
  final text = best.isNearest || nearest == null || best.moreThanNearest <= 0
      ? l.vaWhereNearest(fmtQ(qty), cropLabel(l, crop), v, mn(best.candidate.mandiId, best.candidate.mandiName),
          formatRupees(best.breakdown.net))
      : l.vaWhere(fmtQ(qty), cropLabel(l, crop), v, mn(best.candidate.mandiId, best.candidate.mandiName),
          formatRupees(best.breakdown.net), formatRupees(best.moreThanNearest),
          mn(nearest.candidate.mandiId, nearest.candidate.mandiName));
  return VoiceAnswer(
    query: q.copyWith(variety: v, mandi: best.candidate.mandiName),
    text: text,
    disclaimer: l.vaDisclaimerEstimate,
    target: CompareTarget(crop: crop, variety: v, quantityQ: qty),
    offline: r.fromCache,
  );
}

/// The mandi the farmer named (matched against the mandi list), or null.
Future<({VoiceMandi? mandi, bool notFound})> _namedMandi(VoiceQuery q, VoiceData data) async {
  if (q.mandi == null) return (mandi: null, notFound: false);
  final all = await data.mandis();
  final name = matchMandi(q.mandi!, all.map((m) => m.name));
  final m = name == null ? null : all.where((x) => x.name == name).firstOrNull;
  return (mandi: m, notFound: m == null);
}

/// Nearest mandi with a recent price for crop (+ variety).
PriceRow? _nearestWithData(List<PriceRow> rows, DateTime now) {
  final recent = rows.where((r) => daysOld(r.arrivalDate, now) <= kReferenceMaxDays).toList();
  if (recent.isEmpty) return null;
  return sortRows(recent, PriceSort.nearest).first;
}

/// Resolves the mandi for price / offer / forecast: the named one, else the
/// nearest with a recent price. Also returns the reference row there.
Future<
    ({
      VoiceMandi? mandi,
      PriceRow? row,
      bool nearest,
      String? notFoundName,
      bool fromCache,
    })> _mandiAndRow(VoiceQuery q, VoiceData data) async {
  final crop = q.crop!;
  final named = await _namedMandi(q, data);
  var fromCache = false;
  if (named.mandi != null) {
    final latest = await data.mandiLatest(named.mandi!.id);
    fromCache = latest.fromCache;
    final row = pickReferenceRow(latest.value, crop: crop, variety: q.variety);
    return (mandi: named.mandi, row: row, nearest: false, notFoundName: null, fromCache: fromCache);
  }
  final near = await data.nearbyPrices(crop, q.variety);
  final row = _nearestWithData(near.value, data.now());
  final m = row == null ? null : VoiceMandi(row.mandiId, row.mandiName, district: row.district);
  // the nearest mandi's own reference row (FAQ grade first)
  PriceRow? ref = row;
  if (row != null) {
    ref = pickReferenceRow(near.value.where((r) => r.mandiId == row.mandiId).toList(),
            crop: crop, variety: q.variety ?? row.variety) ??
        row;
  }
  return (
    mandi: m,
    row: ref,
    nearest: true,
    notFoundName: named.notFound ? q.mandi : null,
    fromCache: near.fromCache,
  );
}

Future<VoiceAnswer> _price(VoiceQuery q, VoiceData data, AppLocalizations l, MandiNamer mn) async {
  final crop = q.crop!;
  final now = data.now();
  final r = await _mandiAndRow(q, data);
  final prefix = r.notFoundName == null ? '' : '${l.vaMandiNotFound(r.notFoundName!)} ';
  if (r.mandi == null) {
    return VoiceAnswer(query: q, text: '$prefix${l.vaNoPriceNear(cropLabel(l, crop))}',
        target: const ScreenTarget(VoiceScreen.mandis), offline: r.fromCache);
  }
  final row = r.row;
  if (row == null) {
    return VoiceAnswer(
      query: q.copyWith(mandi: r.mandi!.name),
      text: '$prefix${l.vaNoPrice(cropLabel(l, crop), mn(r.mandi!.id, r.mandi!.name))}',
      target: MandiTarget(mandiId: r.mandi!.id, crop: crop, variety: q.variety),
      offline: r.fromCache,
    );
  }
  final text = l.vaPrice(cropLabel(l, crop), row.variety, mn(row.mandiId, row.mandiName), formatRupees(row.modalPrice.round()),
      _when(l, row.arrivalDate, now));
  return VoiceAnswer(
    query: q.copyWith(variety: row.variety, mandi: row.mandiName),
    text: '$prefix$text${r.nearest ? ' ${l.vaNearestNote}' : ''}',
    target: MandiTarget(mandiId: row.mandiId, crop: crop, variety: row.variety),
    offline: r.fromCache,
  );
}

Future<VoiceAnswer> _offer(VoiceQuery q, VoiceData data, AppLocalizations l, MandiNamer mn) async {
  final crop = q.crop!, offer = q.offerPrice!;
  final r = await _mandiAndRow(q, data);
  final prefix = r.notFoundName == null ? '' : '${l.vaMandiNotFound(r.notFoundName!)} ';
  final target = CheckOfferTarget(
      crop: crop, variety: r.row?.variety ?? q.variety, mandi: r.mandi, quantityQ: q.quantityQ, offer: offer);
  if (r.mandi == null) {
    return VoiceAnswer(query: q, text: '$prefix${l.vaNoPriceNear(cropLabel(l, crop))}', target: target,
        offline: r.fromCache);
  }
  final a = assessOffer(offer, r.row == null ? null : OfferReference.fromRow(r.row!),
      now: data.now(), quantityQ: q.quantityQ);
  final resolved = q.copyWith(mandi: r.mandi!.name, variety: r.row?.variety);
  if (!a.hasVerdict) {
    return VoiceAnswer(query: resolved, text: '$prefix${l.vaOfferNoRef(cropLabel(l, crop), mn(r.mandi!.id, r.mandi!.name))}',
        target: target, offline: r.fromCache);
  }
  final ref = a.reference!;
  final parts = <String>[
    l.vaOffer(formatRupees(offer.round()), mn(r.mandi!.id, r.mandi!.name), verdictText(l, a.verdict!), formatRupees(ref.modal.round()),
        _when(l, ref.date, data.now())),
  ];
  final diff = a.diffPerQ!.round();
  if (diff != 0) {
    parts.add(diff < 0 ? l.vaOfferLess(formatRupees(-diff)) : l.vaOfferMore(formatRupees(diff)));
    final total = a.diffTotal?.round();
    if (total != null && total != 0) {
      final qty = fmtQ(q.quantityQ!);
      parts.add(total < 0 ? l.vaOfferTotalLess(qty, formatRupees(-total)) : l.vaOfferTotalMore(qty, formatRupees(total)));
    }
  }
  return VoiceAnswer(
    query: resolved,
    text: '$prefix${parts.join(' ')}${r.nearest ? ' ${l.vaNearestNote}' : ''}',
    disclaimer: l.offerInfoOnly,
    target: target,
    offline: r.fromCache,
  );
}

Future<VoiceAnswer> _wait(VoiceQuery q, VoiceData data, AppLocalizations l, MandiNamer mn) async {
  final crop = q.crop!;
  final r = await _mandiAndRow(q, data);
  final prefix = r.notFoundName == null ? '' : '${l.vaMandiNotFound(r.notFoundName!)} ';
  if (r.mandi == null) {
    return VoiceAnswer(query: q, text: '$prefix${l.vaNoPriceNear(cropLabel(l, crop))}',
        disclaimer: l.fcDisclaimer, target: const ScreenTarget(VoiceScreen.mandis), offline: r.fromCache);
  }
  final mandi = r.mandi!;
  final variety = r.row?.variety ?? q.variety;
  final target = MandiTarget(mandiId: mandi.id, crop: crop, variety: variety, forecast: true);
  final resolved = q.copyWith(mandi: mandi.name, variety: variety);
  String headline;
  String? sentence, before;
  var offline = r.fromCache;
  if (variety == null) {
    headline = noForecastText(l, NoForecastReason.noVariety, crop);
  } else {
    final b = await data.forecast(mandiId: mandi.id, crop: crop, variety: variety);
    offline = offline || b.fromCache;
    final costs = data.holdingCosts(crop);
    final rows = b.value.rows;
    final all = [for (final f in rows) verdictFor(f, costs, quantityQ: q.quantityQ)];
    // Tiers: only 'direction' horizons may say "waiting may help" / "sell now"; a
    // 'range' horizon only says "can't say clearly up or down"; none -> no forecast.
    final usable = all.where((v) => v.verdict != SellVerdict.noForecast).toList();
    final direction = usable.where((v) => v.forecast.tier == ForecastTier.direction).toList();
    var asked = q.horizonDays == null ? null : usable.where((v) => v.forecast.horizonDays == q.horizonDays).firstOrNull;
    if (asked != null && asked.forecast.tier != ForecastTier.direction) {
      // the farmer named a range-only horizon: say so, then what the direction horizons say
      before = '${l.vaWaitRangeAsked(asked.forecast.horizonDays)} ';
      asked = null;
    }
    final head = asked ?? summaryVerdict(direction) ?? (usable.isEmpty ? null : usable.first);
    if (head != null && head.forecast.tier != ForecastTier.direction) {
      sentence = l.vaWaitRange(mn(mandi.id, mandi.name), cropLabel(l, crop));
      before = null; // no direction horizon either: one "can't say clearly" is enough
    } else if (head != null && head.verdict == SellVerdict.waitMayHelp && head.gain != null) {
      // a spoken sentence instead of the card's "+₹974" headline
      final amount = formatRupees(head.gain!.abs().round());
      final days = head.forecast.horizonDays, qty = q.quantityQ;
      sentence = qty != null && qty > 0
          ? l.vaWaitGainTotal(mn(mandi.id, mandi.name), cropLabel(l, crop), amount, fmtQ(qty), days)
          : l.vaWaitGainPerQ(mn(mandi.id, mandi.name), cropLabel(l, crop), amount, days);
    }
    headline = head == null
        ? noForecastText(l, noForecastReason(rows: rows, lastMadeOn: b.value.lastMadeOn), crop,
            lastMadeOn: b.value.lastMadeOn)
        : headlineLabel(l, head, q.quantityQ);
  }
  sentence ??= l.vaWait(cropLabel(l, crop), mn(mandi.id, mandi.name), headline);
  return VoiceAnswer(
    query: resolved,
    text: '$prefix${before ?? ''}$sentence${r.nearest ? ' ${l.vaNearestNote}' : ''}',
    disclaimer: l.fcDisclaimer,
    target: target,
    offline: offline,
  );
}

Future<VoiceAnswer> _dues(VoiceQuery q, VoiceData data, AppLocalizations l) async {
  final now = data.now();
  final all = await data.sales();
  final s = seasonSummary(all, now);
  final owing = all
      .where((x) => x.stage == SaleStage.sold && sameSeason(x.saleDate, now) && x.balance > 0)
      .length;
  final text = s.pendingDues <= 0
      ? l.vaDuesNone
      : l.vaDues(formatRupees(s.pendingDues.round()), owing, s.overdue);
  return VoiceAnswer(query: q, text: text, target: const ScreenTarget(VoiceScreen.sales));
}
