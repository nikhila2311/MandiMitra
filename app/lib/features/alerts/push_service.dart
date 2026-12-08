import 'dart:async';
import 'dart:convert';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

enum PushPermission { granted, denied, notDetermined, unavailable }

/// A push that arrived while the app was open.
class ForegroundPush {
  const ForegroundPush({required this.title, required this.body, required this.data});
  final String title, body;
  final Map<String, String> data;
}

/// Android channel ids (send-push uses the same) with names in the app language.
class ChannelNames {
  const ChannelNames(this.names);

  /// id -> (name, description)
  final Map<String, (String, String)> names;
}

const kChannelIds = ['price_alerts', 'pooling', 'payments', 'forecast_digest', 'mandi_status'];

/// Everything the app needs from FCM + local notifications (fakes in tests).
abstract class PushService {
  /// Creates/renames the channels; safe to call again when the language changes.
  Future<void> init(ChannelNames channels);
  Future<PushPermission> permission();

  /// Shows the system dialog on Android 13+ (no-op result elsewhere).
  Future<PushPermission> requestPermission();
  Future<String?> token();
  Stream<String> get tokenRefresh;
  Future<void> deleteToken();

  /// The push (or foreground notification) that started the app, if any. Once.
  Future<Map<String, String>?> initialTap();

  /// Taps while the app is running in the background or foreground.
  Stream<Map<String, String>> get taps;
  Stream<ForegroundPush> get foreground;
  Future<void> showLocal(ForegroundPush p, {required String channel});
  Future<String?> appVersion();
}

/// Firebase not set up (tests, a build without google-services.json): no pushes.
class NoopPushService implements PushService {
  @override
  Future<void> init(ChannelNames channels) async {}
  @override
  Future<PushPermission> permission() async => PushPermission.unavailable;
  @override
  Future<PushPermission> requestPermission() async => PushPermission.unavailable;
  @override
  Future<String?> token() async => null;
  @override
  Stream<String> get tokenRefresh => const Stream.empty();
  @override
  Future<void> deleteToken() async {}
  @override
  Future<Map<String, String>?> initialTap() async => null;
  @override
  Stream<Map<String, String>> get taps => const Stream.empty();
  @override
  Stream<ForegroundPush> get foreground => const Stream.empty();
  @override
  Future<void> showLocal(ForegroundPush p, {required String channel}) async {}
  @override
  Future<String?> appVersion() async => null;
}

Map<String, String> _stringMap(Map<String, dynamic> m) => {for (final e in m.entries) e.key: '${e.value}'};

Map<String, String>? _decodePayload(String? s) {
  if (s == null || s.isEmpty) return null;
  try {
    return _stringMap(jsonDecode(s) as Map<String, dynamic>);
  } catch (_) {
    return null;
  }
}

PushPermission _fromFcm(AuthorizationStatus s) => switch (s) {
      AuthorizationStatus.authorized || AuthorizationStatus.provisional => PushPermission.granted,
      AuthorizationStatus.denied || AuthorizationStatus.deniedPermanently => PushPermission.denied,
      AuthorizationStatus.notDetermined => PushPermission.notDetermined,
    };

class FirebasePushService implements PushService {
  final _local = FlutterLocalNotificationsPlugin();
  final _taps = StreamController<Map<String, String>>.broadcast();
  bool _initialised = false;
  Map<String, String>? _launchTap;
  bool _initialTaken = false;
  int _nextId = 1;

  FirebaseMessaging get _fcm => FirebaseMessaging.instance;

  @override
  Future<void> init(ChannelNames channels) async {
    final android = _local.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (!_initialised) {
      _initialised = true;
      await _local.initialize(
        settings: const InitializationSettings(android: AndroidInitializationSettings('ic_stat_notify')),
        onDidReceiveNotificationResponse: (r) {
          final d = _decodePayload(r.payload);
          if (d != null) _taps.add(d);
        },
      );
      final launch = await _local.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) {
        _launchTap = _decodePayload(launch!.notificationResponse?.payload);
      }
      FirebaseMessaging.onMessageOpenedApp.listen((m) => _taps.add(_stringMap(m.data)));
    }
    for (final id in kChannelIds) {
      final n = channels.names[id];
      if (n == null) continue;
      await android?.createNotificationChannel(AndroidNotificationChannel(
        id,
        n.$1,
        description: n.$2,
        importance: Importance.high,
      ));
    }
  }

  @override
  Future<PushPermission> permission() async => _fromFcm((await _fcm.getNotificationSettings()).authorizationStatus);

  @override
  Future<PushPermission> requestPermission() async => _fromFcm((await _fcm.requestPermission()).authorizationStatus);

  // firebase_messaging 17 deprecates the token API in favour of register()/onRegistered,
  // which report a registration id whose use as an HTTP v1 `message.token` is not
  // documented yet. The classic FCM registration token is what send-push sends to.
  @override
  // ignore: deprecated_member_use
  Future<String?> token() => _fcm.getToken();

  @override
  // ignore: deprecated_member_use
  Stream<String> get tokenRefresh => _fcm.onTokenRefresh;

  @override
  // ignore: deprecated_member_use
  Future<void> deleteToken() => _fcm.deleteToken();

  @override
  Future<Map<String, String>?> initialTap() async {
    if (_initialTaken) return null;
    _initialTaken = true;
    final m = await _fcm.getInitialMessage();
    if (m != null) return _stringMap(m.data);
    return _launchTap;
  }

  @override
  Stream<Map<String, String>> get taps => _taps.stream;

  @override
  Stream<ForegroundPush> get foreground => FirebaseMessaging.onMessage.map((m) => ForegroundPush(
        title: m.notification?.title ?? '',
        body: m.notification?.body ?? '',
        data: _stringMap(m.data),
      ));

  @override
  Future<void> showLocal(ForegroundPush p, {required String channel}) => _local.show(
        id: _nextId++,
        title: p.title,
        body: p.body,
        payload: jsonEncode(p.data),
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            channel,
            channel,
            importance: Importance.high,
            priority: Priority.high,
            styleInformation: BigTextStyleInformation(p.body),
          ),
        ),
      );

  @override
  Future<String?> appVersion() async {
    final i = await PackageInfo.fromPlatform();
    return '${i.version}+${i.buildNumber}';
  }
}

/// Set true in main() once Firebase.initializeApp() succeeded.
final firebaseReadyProvider = Provider<bool>((ref) => false);

final pushServiceProvider = Provider<PushService>(
  (ref) => ref.watch(firebaseReadyProvider) ? FirebasePushService() : NoopPushService(),
);
