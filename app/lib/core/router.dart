import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/alerts/alerts_screen.dart';
import '../features/alerts/notification_prefs_screen.dart';
import '../features/alerts/rule_form_screen.dart';
import '../features/auth/login_screen.dart';
import '../features/auth/session.dart';
import '../features/compare/compare_page.dart';
import '../features/auth/splash_screen.dart';
import '../features/home/home_page.dart';
import '../features/home/about_screen.dart';
import '../features/home/home_shell.dart';
import '../features/home/settings_screen.dart';
import '../features/pooling/find_trips_screen.dart';
import '../features/pooling/pooling_home.dart';
import '../features/pooling/post_trip_screen.dart';
import '../features/pooling/trip_detail_screen.dart';
import '../features/prices/mandi_detail_screen.dart';
import '../features/prices/mandis_page.dart';
import '../features/profile/profile_setup_screen.dart';
import '../features/sales/check_offer_screen.dart';
import '../features/sales/my_sales_page.dart';
import '../features/sales/sale_form_screen.dart';
import '../features/welcome/welcome_screen.dart';
import 'permission_rationale.dart';

abstract class Routes {
  static const splash = '/';
  static const welcome = '/welcome';
  static const login = '/login';
  static const setup = '/setup';
  static const home = '/home';
  static const compare = '/compare';
  static const mandis = '/mandis';
  static const pooling = '/pooling';
  static const sales = '/sales';
  static const settings = '/settings';
  static const editProfile = '/settings/profile';
  static const checkOffer = '/check-offer';
  static const sale = '/sale';
  static const alerts = '/alerts';
  static const alertRule = '/alerts/rule';
  static const alertPrefs = '/alerts/prefs';
  static const about = '/settings/about';
}

const _entryRoutes = {Routes.splash, Routes.welcome, Routes.login, Routes.setup};

/// Pure redirect rule (unit-tested). [welcomeDone]: the first-run welcome was seen.
String? redirectFor(SessionStatus status, String location, {bool welcomeDone = true}) {
  switch (status) {
    case SessionStatus.loading:
    case SessionStatus.error:
    case SessionStatus.notConfigured:
    case SessionStatus.noInternet:
      return location == Routes.splash ? null : Routes.splash;
    case SessionStatus.signedOut:
      final entry = welcomeDone ? Routes.login : Routes.welcome;
      return location == entry ? null : entry;
    case SessionStatus.needsProfile:
      return location == Routes.setup ? null : Routes.setup;
    case SessionStatus.ready:
      return _entryRoutes.contains(location) ? Routes.home : null;
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<SessionStatus>(ref.read(sessionProvider).status);
  ref.listen(sessionProvider, (_, next) => refresh.value = next.status);
  final welcome = ValueNotifier<bool>(ref.read(welcomeDoneProvider));
  ref.listen(welcomeDoneProvider, (_, next) => welcome.value = next);
  ref.onDispose(welcome.dispose);
  ref.onDispose(refresh.dispose);

  GoRoute tab(String path, Widget page) =>
      GoRoute(path: path, pageBuilder: (_, _) => NoTransitionPage(child: page));

  final router = GoRouter(
    navigatorKey: ref.read(rootNavigatorKeyProvider),
    initialLocation: Routes.splash,
    refreshListenable: Listenable.merge([refresh, welcome]),
    redirect: (context, state) => redirectFor(ref.read(sessionProvider).status, state.matchedLocation,
        welcomeDone: ref.read(welcomeDoneProvider)),
    routes: [
      GoRoute(path: Routes.splash, builder: (_, _) => const SplashScreen()),
      GoRoute(path: Routes.welcome, builder: (_, _) => const WelcomeScreen()),
      GoRoute(path: Routes.login, builder: (_, _) => const LoginScreen()),
      GoRoute(path: Routes.setup, builder: (_, _) => const ProfileSetupScreen()),
      GoRoute(
        path: Routes.settings,
        builder: (_, _) => const SettingsScreen(),
        routes: [
          GoRoute(
            path: 'profile',
            builder: (_, _) => const ProfileSetupScreen(editing: true),
          ),
          GoRoute(path: 'about', builder: (_, _) => const AboutScreen()),
        ],
      ),
      GoRoute(
        path: Routes.alerts,
        builder: (_, s) => AlertsScreen(
          key: ValueKey(s.uri.queryParameters['tab']),
          tab: s.uri.queryParameters['tab'] == 'rules' ? AlertsTab.rules : AlertsTab.inbox,
        ),
        routes: [
          GoRoute(
            path: 'rule',
            builder: (_, s) => RuleFormScreen(args: s.extra is RuleFormArgs ? s.extra as RuleFormArgs : const RuleFormArgs()),
          ),
          GoRoute(path: 'prefs', builder: (_, _) => const NotificationPrefsScreen()),
        ],
      ),
      GoRoute(
        path: Routes.checkOffer,
        builder: (_, s) => CheckOfferScreen(args: s.extra is CheckOfferArgs ? s.extra as CheckOfferArgs : null),
      ),
      GoRoute(
        path: Routes.sale,
        redirect: (_, s) => s.extra is SaleFormArgs ? null : Routes.sales,
        builder: (_, s) => SaleFormScreen(args: s.extra! as SaleFormArgs),
      ),
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => HomeShell(shell: shell),
        branches: [
          StatefulShellBranch(routes: [tab(Routes.home, const HomePage())]),
          StatefulShellBranch(routes: [tab(Routes.compare, const ComparePage())]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: Routes.mandis,
              pageBuilder: (_, _) => const NoTransitionPage(child: MandisPage()),
              routes: [
                GoRoute(
                  path: 'mandi/:id',
                  // query parameters: deep links from notifications (crop, variety, forecast=1)
                  builder: (_, s) => MandiDetailScreen(
                    mandiId: int.parse(s.pathParameters['id']!),
                    args: s.extra is MandiDetailArgs ? s.extra as MandiDetailArgs : null,
                    initialCrop: s.uri.queryParameters['crop'],
                    initialVariety: s.uri.queryParameters['variety'],
                    focusForecast: s.uri.queryParameters['forecast'] == '1',
                  ),
                ),
              ],
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: Routes.pooling,
              pageBuilder: (_, _) => const NoTransitionPage(child: PoolingHome()),
              routes: [
                GoRoute(path: 'post', builder: (_, _) => const PostTripScreen()),
                GoRoute(
                  path: 'find',
                  builder: (_, s) => FindTripsScreen(
                      args: s.extra is FindTripsArgs ? s.extra as FindTripsArgs : null),
                ),
                GoRoute(
                  path: 'trip/:id',
                  builder: (_, s) => TripDetailScreen(
                    tripId: int.parse(s.pathParameters['id']!),
                    myQuantity: s.extra is double ? s.extra as double : null,
                  ),
                ),
              ],
            ),
          ]),
          StatefulShellBranch(routes: [tab(Routes.sales, const MySalesPage())]),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
