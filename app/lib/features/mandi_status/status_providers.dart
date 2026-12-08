import 'dart:async';
import 'dart:io' show SocketException;

import 'package:flutter/foundation.dart' show kDebugMode, listEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/connectivity.dart';
import '../pooling/pooling_providers.dart' show clockProvider;
import '../prices/price_models.dart';
import '../prices/price_providers.dart' show priceCacheProvider, trackOffline;
import '../prices/price_repository.dart' show PriceCache;
import '../profile/location_service.dart';
import 'status_logic.dart';
import 'status_models.dart';
import 'status_repository.dart';

/// Re-read open statuses this often (reports fade with time even without new ones).
/// null = never (tests).
final statusRefreshIntervalProvider = Provider<Duration?>((ref) => const Duration(minutes: 5));

void _refreshEvery(Ref ref) {
  final every = ref.watch(statusRefreshIntervalProvider);
  if (every == null) return;
  final t = Timer(every, ref.invalidateSelf);
  ref.onDispose(t.cancel);
}

/// Realtime pings for one mandi (count of changes seen while listened to).
final mandiActivityProvider = StreamProvider.family<int, int>((ref, mandiId) {
  var n = 0;
  return ref.watch(mandiStatusRepositoryProvider).activity(mandiId: mandiId).map((_) => ++n);
});

/// Realtime pings for any mandi (the changed mandi's id), for lists.
final anyMandiActivityProvider = StreamProvider<int>((ref) => ref.watch(mandiStatusRepositoryProvider).activity());

/// Rebuild when this mandi's reports / votes / tips change.
void _followMandi(Ref ref, int mandiId) {
  ref.listen(mandiActivityProvider(mandiId), (prev, next) {
    if (next.hasValue && next.value != prev?.value) ref.invalidateSelf();
  });
}

Future<Cached<T>> _cached<T>(Ref ref, List<Object?> key, Future<T> Function() fetch, Object? Function(T) encode,
        T Function(Object?) decode) =>
    trackOffline(
        ref,
        () => ref.read(priceCacheProvider).load(
              key: PriceCache.key(key),
              fetch: fetch,
              encode: encode,
              decode: decode,
              now: ref.read(clockProvider),
            ));

final mandiStatusProvider = FutureProvider.family<Cached<MandiStatus>, int>((ref, mandiId) {
  _followMandi(ref, mandiId);
  _refreshEvery(ref);
  return _cached(ref, ['status', mandiId], () => ref.read(mandiStatusRepositoryProvider).status(mandiId),
      (v) => v.toJson(), (j) => MandiStatus.fromJson((j as Map).cast<String, dynamic>()));
});

final mandiReportsProvider = FutureProvider.family<Cached<List<MandiReport>>, int>((ref, mandiId) {
  _followMandi(ref, mandiId);
  return _cached(
      ref,
      ['status-reports', mandiId],
      () => ref.read(mandiStatusRepositoryProvider).reports(mandiId),
      (v) => [for (final r in v) r.toJson()],
      (j) => [for (final x in j as List) MandiReport.fromJson((x as Map).cast<String, dynamic>())]);
});

final mandiPostsProvider = FutureProvider.family<Cached<List<MandiPost>>, int>((ref, mandiId) {
  _followMandi(ref, mandiId);
  return _cached(
      ref,
      ['status-posts', mandiId],
      () => ref.read(mandiStatusRepositoryProvider).posts(mandiId),
      (v) => [for (final p in v) p.toJson()],
      (j) => [for (final x in j as List) MandiPost.fromJson((x as Map).cast<String, dynamic>())]);
});

/// Where the mandi is (saved for offline).
final mandiPlaceProvider = FutureProvider.family<MandiPlace?, int>((ref, mandiId) async {
  final r = await _cached(ref, ['place', mandiId], () => ref.read(mandiStatusRepositoryProvider).place(mandiId),
      (v) => v?.toJson(), (j) => j == null ? null : MandiPlace.fromJson((j as Map).cast<String, dynamic>()));
  return r.value;
});

/// A set of mandi ids as a provider key (sorted, no duplicates; equal by value).
class MandiIds {
  MandiIds(Iterable<int> ids) : ids = (ids.toSet().toList()..sort());
  final List<int> ids;
  @override
  bool operator ==(Object other) => other is MandiIds && listEquals(other.ids, ids);
  @override
  int get hashCode => Object.hashAll(ids);
}

/// Live statuses for a list screen, one call. Mandis without one are absent.
/// Not saved for offline: a list without fresh data simply shows no chips.
final liveStatusesProvider = FutureProvider.family<Map<int, MandiStatus>, MandiIds>((ref, key) async {
  ref.listen(anyMandiActivityProvider, (_, next) {
    if (next.hasValue && key.ids.contains(next.value)) ref.invalidateSelf();
  });
  _refreshEvery(ref);
  if (key.ids.isEmpty) return const {};
  return ref.read(mandiStatusRepositoryProvider).statusMany(key.ids);
});

// ------------------------------------------------------------------ location

/// Developer tools (the "pretend I'm at this mandi" switch). Always false in a release
/// build: [kDebugMode] is a compile-time constant there, so the code is removed.
final debugToolsProvider = Provider<bool>((ref) => kDebugMode);

/// DEBUG ONLY: use the mandi's own position instead of GPS. In memory, off at start.
class PretendAtMandi extends Notifier<bool> {
  @override
  bool build() => false;
  void set(bool v) => state = kDebugMode && ref.read(debugToolsProvider) && v;
}

final pretendAtMandiProvider = NotifierProvider<PretendAtMandi, bool>(PretendAtMandi.new);

/// The phone's position for a report / vote at [place].
Future<LocationResult> locateFor(Ref ref, MandiPlace? place) async {
  if (kDebugMode && ref.read(debugToolsProvider) && ref.read(pretendAtMandiProvider) && place != null && place.verified) {
    return LocationResult(LocationOutcome.ok, lat: place.lat, lng: place.lng);
  }
  return ref.read(locationServiceProvider).current();
}

sealed class NearState {
  const NearState();
}

class NearUnchecked extends NearState {
  const NearUnchecked();
}

class NearChecking extends NearState {
  const NearChecking();
}

class NearYes extends NearState {
  const NearYes();
}

class NearNo extends NearState {
  const NearNo(this.error);

  /// why not: too far (with metres) / no location / mandi unverified
  final StatusException error;
}

/// Is the farmer at this mandi? Checked only when asked (no GPS prompt on opening).
class NearMandi extends Notifier<NearState> {
  NearMandi(this.mandiId);
  final int mandiId;

  @override
  NearState build() {
    ref.listen(pretendAtMandiProvider, (_, on) => on ? check() : state = const NearUnchecked());
    return const NearUnchecked();
  }

  void markNear() => state = const NearYes();

  /// Locates the phone; returns the position when within [kReportRadiusM], else throws
  /// a [StatusException] (and remembers the answer for the vote buttons).
  Future<({double lat, double lng})> check() async {
    state = const NearChecking();
    try {
      final p = await locateHere(ref, mandiId);
      if (ref.mounted) state = const NearYes();
      return p;
    } on StatusException catch (e) {
      if (ref.mounted) state = NearNo(e);
      rethrow;
    } catch (_) {
      if (ref.mounted) state = const NearUnchecked();
      rethrow;
    }
  }
}

final nearMandiProvider = NotifierProvider.family<NearMandi, NearState, int>(NearMandi.new);

Future<({double lat, double lng})> locateHere(Ref ref, int mandiId) async {
  final place = await ref.read(mandiPlaceProvider(mandiId).future);
  if (place != null && !place.verified) throw const StatusException(StatusErrorCode.mandiUnverified);
  final r = await locateFor(ref, place);
  switch (r.outcome) {
    case LocationOutcome.denied:
      throw const StatusException(StatusErrorCode.locationDenied);
    case LocationOutcome.serviceOff:
      throw const StatusException(StatusErrorCode.locationOff);
    case LocationOutcome.failed:
      throw const StatusException(StatusErrorCode.locationFailed);
    case LocationOutcome.ok:
      break;
  }
  if (r.lat == null || r.lng == null) throw const StatusException(StatusErrorCode.locationFailed);
  if (place != null) {
    final d = distanceM(r.lat!, r.lng!, place.lat!, place.lng!);
    if (d > kReportRadiusM) throw StatusException(StatusErrorCode.tooFar, meters: d);
  }
  return (lat: r.lat!, lng: r.lng!);
}

// ------------------------------------------------------------------ actions

/// Report / vote / tip actions. Nothing is queued offline (a report would be stale).
class StatusActions {
  StatusActions(this.ref);
  final Ref ref;
  MandiStatusRepository get _repo => ref.read(mandiStatusRepositoryProvider);

  Future<void> _requireOnline() async {
    if (!await ref.read(connectivityProvider).isOnline()) throw const SocketException('offline');
  }

  void _refresh(int mandiId) {
    ref.invalidate(mandiStatusProvider(mandiId));
    ref.invalidate(mandiReportsProvider(mandiId));
  }

  Future<void> submitReport(int mandiId, ReportDraft d) async {
    await _requireOnline();
    final at = await ref.read(nearMandiProvider(mandiId).notifier).check();
    await _repo.submitReport(mandiId, at.lat, at.lng, d);
    _refresh(mandiId);
  }

  Future<void> vote(int mandiId, int reportId, bool stillTrue) async {
    await _requireOnline();
    final at = await ref.read(nearMandiProvider(mandiId).notifier).check();
    await _repo.vote(reportId, stillTrue, at.lat, at.lng);
    _refresh(mandiId);
  }

  Future<void> post(int mandiId, String text, String? crop) async {
    await _requireOnline();
    await _repo.createPost(mandiId, text, crop);
    ref.invalidate(mandiPostsProvider(mandiId));
  }

  Future<void> deletePost(int mandiId, int postId) async {
    await _requireOnline();
    await _repo.deletePost(postId);
    ref.invalidate(mandiPostsProvider(mandiId));
  }

  Future<bool> flag(int mandiId, int postId, FlagReason reason) async {
    await _requireOnline();
    final hidden = await _repo.flagPost(postId, reason);
    ref.invalidate(mandiPostsProvider(mandiId));
    return hidden;
  }
}

final statusActionsProvider = Provider<StatusActions>(StatusActions.new);
