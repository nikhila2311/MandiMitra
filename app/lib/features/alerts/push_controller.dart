import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/locale.dart';
import '../../core/router.dart';
import '../../l10n/app_localizations.dart';
import '../auth/session.dart';
import '../sales/sale_form_screen.dart' show SaleFormArgs;
import '../sales/sales_store.dart';
import 'alert_logic.dart';
import 'alerts_local.dart';
import 'alerts_repository.dart';
import 'alerts_store.dart';
import 'push_service.dart';
import '../../core/permission_rationale.dart';

ChannelNames channelNames(AppLocalizations l) => ChannelNames({
      'price_alerts': (l.channelPriceAlerts, l.channelPriceAlertsDesc),
      'pooling': (l.channelPooling, l.channelPoolingDesc),
      'payments': (l.channelPayments, l.channelPaymentsDesc),
      'forecast_digest': (l.channelForecastDigest, l.channelForecastDigestDesc),
      'mandi_status': (l.channelMandiStatus, l.channelMandiStatusDesc),
    });

/// Push permission, this phone's token on the server, and opening the right screen
/// when a notification is tapped (cold start, background, foreground).
///
/// Permission is never asked at launch: [askPermission] is called after the farmer
/// sets up a first alert / turns on a notification type / posts or requests a trip.
class PushController extends Notifier<PushPermission> {
  PushService get _push => ref.read(pushServiceProvider);
  final _subs = <StreamSubscription<Object?>>[];
  Map<String, String>? _pendingTap;
  bool _started = false;

  @override
  PushPermission build() {
    ref.onDispose(() {
      for (final s in _subs) {
        s.cancel();
      }
    });
    final hooks = ref.read(signOutHooksProvider)..add(unregister);
    ref.onDispose(() => hooks.remove(unregister));
    final push = ref.watch(pushServiceProvider);
    _subs
      ..add(push.taps.listen(handleTap))
      ..add(push.foreground.listen(_onForeground))
      ..add(push.tokenRefresh.listen((_) => _register()));
    ref.listen(sessionProvider.select((s) => (s.status, s.userId)), (_, next) {
      if (next.$1 == SessionStatus.ready) {
        _register();
        _openPending();
      }
    });
    ref.listen(localeProvider, (_, loc) => _initChannels());
    Future.microtask(_start);
    return PushPermission.unavailable;
  }

  Future<void> _initChannels() async {
    try {
      await _push.init(channelNames(lookupAppLocalizations(ref.read(localeProvider))));
    } catch (_) {/* channels are best effort */}
  }

  Future<void> _start() async {
    if (_started || !ref.mounted) return;
    _started = true;
    await _initChannels();
    try {
      final p = await _push.permission();
      if (!ref.mounted) return;
      state = p;
      final tap = await _push.initialTap(); // the push that opened the app (cold start)
      if (tap != null) handleTap(tap);
    } catch (_) {/* no Firebase: stays unavailable */}
    await _register();
  }

  /// Ask once (Android 13+ dialog). Later calls only refresh the state.
  Future<PushPermission> askPermission() async {
    if (state == PushPermission.unavailable && !_started) await _start();
    if (state == PushPermission.granted || state == PushPermission.unavailable) {
      await _register();
      return state;
    }
    final sp = ref.read(sharedPrefsProvider);
    if (sp.getBool(pushAskedKey) ?? false) {
      state = await _push.permission();
    } else {
      // plain-words reason first; "Not now" keeps the system dialog for later
      if (!await ref.read(permissionExplainerProvider)(AppPermission.notifications)) return state;
      await sp.setBool(pushAskedKey, true);
      state = await _push.requestPermission();
    }
    await _register();
    return state;
  }

  /// Save this phone's token for the signed-in farmer (permission granted only).
  Future<void> _register() async {
    final s = ref.read(sessionProvider);
    final uid = s.userId;
    if (!ref.mounted || uid == null || s.status != SessionStatus.ready || state != PushPermission.granted) return;
    try {
      final token = await _push.token();
      if (token == null || !ref.mounted) return;
      await ref.read(alertsRepositoryProvider).registerToken(
            token,
            platform: 'android',
            appVersion: await _push.appVersion(),
          );
      await ref.read(sharedPrefsProvider).setString(pushTokenKey(uid), token);
    } catch (_) {/* offline: next start / token refresh / sign-in tries again */}
  }

  /// Before sign-out (still signed in): remove this phone's token from the server
  /// and from FCM, so no more pushes reach this phone for [uid].
  Future<void> unregister(String uid) async {
    final sp = ref.read(sharedPrefsProvider);
    final token = sp.getString(pushTokenKey(uid));
    if (token != null) {
      try {
        await ref.read(alertsRepositoryProvider).deleteToken(token).timeout(const Duration(seconds: 6));
      } catch (_) {/* offline: FCM token is deleted below, send-push drops it as dead */}
    }
    try {
      await _push.deleteToken();
    } catch (_) {}
    await sp.remove(pushTokenKey(uid));
  }

  Future<void> _onForeground(ForegroundPush p) async {
    unawaited(ref.read(inboxProvider.notifier).refresh());
    try {
      await _push.showLocal(p, channel: channelFor(p.data['type'] ?? ''));
    } catch (_) {}
  }

  /// A notification was tapped: open its screen now, or once signed in.
  void handleTap(Map<String, String> data) {
    _pendingTap = data;
    _openPending();
  }

  void _openPending() {
    final data = _pendingTap;
    if (data == null || !ref.mounted) return;
    if (ref.read(sessionProvider).status != SessionStatus.ready) return; // waits for sign-in
    _pendingTap = null;
    final id = int.tryParse(data['notification_id'] ?? '');
    if (id != null) unawaited(ref.read(inboxProvider.notifier).markRead(id));
    Future.microtask(() => openTarget(ref, targetFor(data['type'] ?? '', data)));
  }
}

final pushControllerProvider = NotifierProvider<PushController, PushPermission>(PushController.new);

const _entryRoutes = {Routes.splash, Routes.login, Routes.setup, ''};

/// Navigate to [t]. Mandi / trip screens open inside their tab (its list underneath);
/// the inbox and a sale record open on top.
Future<void> openTarget(Ref ref, NotifTarget t) async {
  final router = ref.read(routerProvider);
  final here = router.routerDelegate.currentConfiguration.uri.path;
  final atEntry = _entryRoutes.contains(here);
  switch (t) {
    case SaleTarget(:final saleId):
      router.go(Routes.sales);
      var sale = ref.read(salesProvider).byId(saleId);
      if (sale == null) {
        try {
          await ref.read(salesProvider.notifier).sync().timeout(const Duration(seconds: 10));
        } catch (_) {}
        sale = ref.read(salesProvider).byId(saleId);
      }
      if (sale != null) await router.push(Routes.sale, extra: SaleFormArgs(draft: sale));
    case MandiTarget(:final location) || TripTarget(:final location):
      // Inside a bottom-nav tab: `go` (back = that tab's list). Pushing a tab route
      // on top of a full-screen route (inbox) breaks go_router's page keys.
      router.go(location);
    case InboxTarget(:final location):
      if (atEntry) {
        router.go(location);
      } else if (router.state.uri.path != Routes.alerts) {
        unawaited(router.push(location));
      }
  }
}

/// [openTarget] for widgets (inbox taps): `ref.read(notificationOpenerProvider)(t)`.
final notificationOpenerProvider =
    Provider<Future<void> Function(NotifTarget)>((ref) => (t) => openTarget(ref, t));
