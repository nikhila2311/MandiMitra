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

final mandisProvider = FutureProvider<List<Mandi>>(
  (ref) => ref.watch(poolingRepositoryProvider).mandis(),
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
