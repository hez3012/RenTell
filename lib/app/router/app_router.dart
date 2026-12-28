import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../features/owner/owner_shell.dart';
import '../../features/splash/splash_screen.dart';
import '../../features/tenant/tenant_shell.dart';
import '../../features/welcome/welcome_screen.dart';
import '../state/app_session.dart';

/// Router with auth/role guards. Splash is shown while the session restores.
GoRouter createAppRouter(AppSession session) {
  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: session,
    redirect: (BuildContext context, GoRouterState state) {
      final String location = state.matchedLocation;

      if (session.initializing) {
        return location == '/splash' ? null : '/splash';
      }

      final profile = session.profile;
      if (profile == null) {
        return location == '/welcome' ? null : '/welcome';
      }

      if (profile.isOwner) {
        return location == '/owner' ? null : '/owner';
      }
      return location == '/tenant' ? null : '/tenant';
    },
    routes: <RouteBase>[
      GoRoute(
        path: '/splash',
        builder: (BuildContext context, GoRouterState state) =>
            const SplashScreen(),
      ),
      GoRoute(
        path: '/welcome',
        builder: (BuildContext context, GoRouterState state) =>
            const WelcomeScreen(),
      ),
      GoRoute(
        path: '/owner',
        builder: (BuildContext context, GoRouterState state) =>
            const OwnerShell(),
      ),
      GoRoute(
        path: '/tenant',
        builder: (BuildContext context, GoRouterState state) =>
            const TenantShell(),
      ),
    ],
  );
}
