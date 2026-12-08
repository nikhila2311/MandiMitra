import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/locale.dart';
import '../auth/session.dart';
import 'pooling_models.dart';
import 'pooling_repository.dart';

/// Realtime: ticks whenever a visible trip/request changes. Watching it makes a
/// provider refetch, so new requests and acceptances appear without refreshing.
final poolingChangesProvider = StreamProvider.autoDispose<int>(
  (ref) => ref.watch(poolingRepositoryProvider).changes(),
);

/// Full mandi list, kept on the phone so mandi search works offline.
/// Used from the phone for up to [kMandiListMaxAge]; then refetched when online
/// (falls back to the saved copy if the fetch fails).
const kMandiListMaxAge = Duration(days: 1);
// v2: refetch once (saved v1 copies could predate hand-geocoded mandis)
// v3: refetch once for the Telugu names (name_te, migration 014)
const _mandiListKey = 'mandi_list_v3';

class MandiDirectory {
  const MandiDirectory(this.mandis, this.savedAt, {this.offline = false});
  final List<Mandi> mandis;
  final DateTime savedAt;

  /// Fetch failed; [mandis] is the saved copy.
  final bool offline;
}

final mandiDirectoryProvider = FutureProvider<MandiDirectory>((ref) async {
  final prefs = ref.watch(sharedPrefsProvider);
  final now = ref.read(clockProvider)();
  MandiDirectory? saved;
  final raw = prefs.getString(_mandiListKey);
  if (raw != null) {
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      saved = MandiDirectory(
        [for (final j in m['data'] as List) Mandi.fromJson(j as Map<String, dynamic>)],
        DateTime.parse(m['at'] as String),
      );
    } catch (_) {}
  }
  if (saved != null && saved.mandis.isNotEmpty && now.difference(saved.savedAt) < kMandiListMaxAge) return saved;
  try {
    final fresh = await ref.read(poolingRepositoryProvider).mandis();
    await prefs.setString(_mandiListKey, jsonEncode({
      'at': now.toIso8601String(),
      'data': [for (final m in fresh) m.toJson()],
    }));
    return MandiDirectory(fresh, now);
  } catch (e) {
    if (saved != null && saved.mandis.isNotEmpty) {
      return MandiDirectory(saved.mandis, saved.savedAt, offline: true);
    }
    rethrow;
  }
});

final mandisProvider = FutureProvider<List<Mandi>>(
  (ref) async => (await ref.watch(mandiDirectoryProvider.future)).mandis,
);

final poolingOverviewProvider = FutureProvider.autoDispose<PoolingOverview>((ref) async {
  ref.watch(poolingChangesProvider);
  final uid = ref.watch(sessionProvider.select((s) => s.userId));
  if (uid == null) return const PoolingOverview();
  return ref.watch(poolingRepositoryProvider).overview(uid);
});

final tripDetailProvider = FutureProvider.autoDispose.family<TripDetail, int>((ref, id) async {
  ref.watch(poolingChangesProvider);
  return ref.watch(poolingRepositoryProvider).tripDetail(id);
});

/// Last contact phone used, kept on this phone only (prefills the next form).
const _phoneKey = 'pooling_phone';
String savedPoolPhone(WidgetRef ref) => ref.read(sharedPrefsProvider).getString(_phoneKey) ?? '';
Future<void> savePoolPhone(WidgetRef ref, String phone) =>
    ref.read(sharedPrefsProvider).setString(_phoneKey, phone);

/// "Now" (overridden in tests).
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Owner may mark a trip completed only on or after its travel date.
bool canMarkCompleted(Trip trip, DateTime now) =>
    !trip.isClosed && !dateOnly(now).isBefore(dateOnly(trip.travelDate));

/// Opens the phone dialer (overridden in tests).
abstract class Dialer {
  Future<bool> call(String phone);
}

class UrlLauncherDialer implements Dialer {
  @override
  Future<bool> call(String phone) => launchUrl(Uri(scheme: 'tel', path: '+91$phone'));
}

final dialerProvider = Provider<Dialer>((ref) => UrlLauncherDialer());
