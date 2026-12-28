import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../data/models/tenant_enrollment.dart';
import '../../data/models/user_profile.dart';
import '../../features/auth/create_password_screen.dart';
import '../../features/auth/forgot_password_screen.dart';
import '../../features/auth/login_screen.dart';
import '../../features/auth/profile_setup_screen.dart';
import '../../features/auth/register_role_screen.dart';
import '../../features/notifications/notifications_screen.dart';
import '../../features/owner/groups/group_detail_screen.dart';
import '../../features/owner/groups/group_setup_screen.dart';
import '../../features/owner/incidents/owner_create_incident_screen.dart';
import '../../features/owner/incidents/owner_incident_detail_screen.dart';
import '../../features/owner/incidents/owner_incidents_screen.dart';
import '../../features/owner/move_out/owner_move_out_detail_screen.dart';
import '../../features/owner/move_out/owner_move_out_requests_screen.dart';
import '../../features/owner/onboarding/owner_onboarding_screen.dart';
import '../../features/owner/owner_shell.dart';
import '../../features/owner/payments/closed_receivables_screen.dart';
import '../../features/owner/payments/period_detail_screen.dart';
import '../../features/owner/payments/record_payment_screen.dart';
import '../../features/owner/properties/property_detail_screen.dart';
import '../../features/owner/properties/property_form_screen.dart';
import '../../features/owner/room_conditions/owner_room_condition_detail_screen.dart';
import '../../features/owner/room_conditions/owner_room_condition_form_screen.dart';
import '../../features/owner/room_conditions/owner_room_conditions_screen.dart';
import '../../features/owner/rooms/room_detail_screen.dart';
import '../../features/owner/rooms/room_form_screen.dart';
import '../../features/profile/profile_settings_screen.dart';
import '../../features/splash/splash_screen.dart';
import '../../features/tenant/move_out/tenant_move_out_detail_screen.dart';
import '../../features/tenant/move_out/tenant_move_out_form_screen.dart';
import '../../features/tenant/move_out/tenant_move_out_screen.dart';
import '../../features/tenant/onboarding/tenant_enrollment_info_screen.dart';
import '../../features/tenant/onboarding/tenant_enrollment_status_screen.dart';
import '../../features/tenant/onboarding/tenant_join_screen.dart';
import '../../features/tenant/payments/tenant_period_detail_screen.dart';
import '../../features/tenant/reports/tenant_create_incident_screen.dart';
import '../../features/tenant/reports/tenant_incident_detail_screen.dart';
import '../../features/tenant/room_condition/tenant_room_condition_screen.dart';
import '../../features/tenant/tenant_shell.dart';
import '../../features/welcome/welcome_screen.dart';
import '../state/app_session.dart';

/// Router with auth, role, onboarding, and tenant-enrollment guards.
GoRouter createAppRouter(AppSession session) {
  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: session,
    redirect: (BuildContext context, GoRouterState state) =>
        _redirect(session, state.matchedLocation),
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
        path: '/login',
        builder: (BuildContext context, GoRouterState state) =>
            const LoginScreen(),
      ),
      GoRoute(
        path: '/forgot-password',
        builder: (BuildContext context, GoRouterState state) =>
            const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: '/register/password',
        builder: (BuildContext context, GoRouterState state) =>
            const CreatePasswordScreen(),
      ),
      GoRoute(
        path: '/register/profile',
        builder: (BuildContext context, GoRouterState state) =>
            const ProfileSetupScreen(),
      ),
      GoRoute(
        path: '/register/:role',
        builder: (BuildContext context, GoRouterState state) {
          final String role = state.pathParameters['role'] ?? 'owner';
          return RegisterRoleScreen(
            role: role == 'tenant' ? AppRole.tenant : AppRole.owner,
          );
        },
      ),
      GoRoute(
        path: '/owner/onboarding',
        builder: (BuildContext context, GoRouterState state) =>
            const OwnerOnboardingScreen(),
      ),
      GoRoute(
        path: '/owner/properties/new',
        builder: (BuildContext context, GoRouterState state) =>
            const PropertyFormScreen(),
      ),
      GoRoute(
        path: '/owner/properties/:propertyId/rooms/new',
        builder: (BuildContext context, GoRouterState state) =>
            RoomFormScreen(propertyId: state.pathParameters['propertyId']),
      ),
      GoRoute(
        path: '/owner/properties/:propertyId/edit',
        builder: (BuildContext context, GoRouterState state) =>
            PropertyFormScreen(propertyId: state.pathParameters['propertyId']),
      ),
      GoRoute(
        path: '/owner/properties/:propertyId',
        builder: (BuildContext context, GoRouterState state) =>
            PropertyDetailScreen(
              propertyId: state.pathParameters['propertyId']!,
            ),
      ),
      GoRoute(
        path: '/owner/rooms/:roomId/edit',
        builder: (BuildContext context, GoRouterState state) =>
            RoomFormScreen(roomId: state.pathParameters['roomId']),
      ),
      GoRoute(
        path: '/owner/rooms/:roomId/setup-group',
        builder: (BuildContext context, GoRouterState state) =>
            GroupSetupScreen(roomId: state.pathParameters['roomId']!),
      ),
      GoRoute(
        path: '/owner/rooms/:roomId',
        builder: (BuildContext context, GoRouterState state) =>
            RoomDetailScreen(roomId: state.pathParameters['roomId']!),
      ),
      GoRoute(
        path: '/owner/groups/:groupId',
        builder: (BuildContext context, GoRouterState state) =>
            GroupDetailScreen(groupId: state.pathParameters['groupId']!),
      ),
      GoRoute(
        path: '/owner/payments/:periodId/record',
        builder: (BuildContext context, GoRouterState state) =>
            RecordPaymentScreen(
              periodId: state.pathParameters['periodId']!,
              correctsTransactionId: state.uri.queryParameters['corrects'],
            ),
      ),
      GoRoute(
        path: '/owner/payments/:periodId',
        builder: (BuildContext context, GoRouterState state) =>
            PeriodDetailScreen(periodId: state.pathParameters['periodId']!),
      ),
      GoRoute(
        path: '/owner/receivables',
        builder: (BuildContext context, GoRouterState state) =>
            const ClosedReceivablesScreen(),
      ),
      GoRoute(
        path: '/owner/incidents/new',
        builder: (BuildContext context, GoRouterState state) =>
            const OwnerCreateIncidentScreen(),
      ),
      GoRoute(
        path: '/owner/incidents/:incidentId',
        builder: (BuildContext context, GoRouterState state) =>
            OwnerIncidentDetailScreen(
              incidentId: state.pathParameters['incidentId']!,
            ),
      ),
      GoRoute(
        path: '/owner/incidents',
        builder: (BuildContext context, GoRouterState state) =>
            const OwnerIncidentsScreen(),
      ),
      GoRoute(
        path: '/owner/room-conditions/new',
        builder: (BuildContext context, GoRouterState state) =>
            const OwnerRoomConditionFormScreen(),
      ),
      GoRoute(
        path: '/owner/room-conditions/:recordId/edit',
        builder: (BuildContext context, GoRouterState state) =>
            OwnerRoomConditionFormScreen(
              recordId: state.pathParameters['recordId']!,
            ),
      ),
      GoRoute(
        path: '/owner/room-conditions/:recordId',
        builder: (BuildContext context, GoRouterState state) =>
            OwnerRoomConditionDetailScreen(
              recordId: state.pathParameters['recordId']!,
            ),
      ),
      GoRoute(
        path: '/owner/room-conditions',
        builder: (BuildContext context, GoRouterState state) =>
            const OwnerRoomConditionsScreen(),
      ),
      GoRoute(
        path: '/owner/move-out-requests/:requestId',
        builder: (BuildContext context, GoRouterState state) =>
            OwnerMoveOutDetailScreen(
              requestId: state.pathParameters['requestId']!,
            ),
      ),
      GoRoute(
        path: '/owner/move-out-requests',
        builder: (BuildContext context, GoRouterState state) =>
            const OwnerMoveOutRequestsScreen(),
      ),
      GoRoute(
        path: '/notifications',
        builder: (BuildContext context, GoRouterState state) =>
            const NotificationsScreen(),
      ),
      GoRoute(
        path: '/profile',
        builder: (BuildContext context, GoRouterState state) =>
            const ProfileSettingsScreen(),
      ),
      GoRoute(
        path: '/owner',
        builder: (BuildContext context, GoRouterState state) =>
            const OwnerShell(),
      ),
      GoRoute(
        path: '/tenant/join',
        builder: (BuildContext context, GoRouterState state) =>
            const TenantJoinScreen(),
      ),
      GoRoute(
        path: '/tenant/enrollment-info',
        builder: (BuildContext context, GoRouterState state) =>
            const TenantEnrollmentInfoScreen(),
      ),
      GoRoute(
        path: '/tenant/enrollment-status',
        builder: (BuildContext context, GoRouterState state) =>
            const TenantEnrollmentStatusScreen(),
      ),
      GoRoute(
        path: '/tenant/payments/:periodId',
        builder: (BuildContext context, GoRouterState state) =>
            TenantPeriodDetailScreen(
              periodId: state.pathParameters['periodId']!,
            ),
      ),
      GoRoute(
        path: '/tenant/incidents/new',
        builder: (BuildContext context, GoRouterState state) =>
            const TenantCreateIncidentScreen(),
      ),
      GoRoute(
        path: '/tenant/incidents/:incidentId',
        builder: (BuildContext context, GoRouterState state) =>
            TenantIncidentDetailScreen(
              incidentId: state.pathParameters['incidentId']!,
            ),
      ),
      GoRoute(
        path: '/tenant/room-condition',
        builder: (BuildContext context, GoRouterState state) =>
            const TenantRoomConditionScreen(),
      ),
      GoRoute(
        path: '/tenant/move-out/new',
        builder: (BuildContext context, GoRouterState state) =>
            const TenantMoveOutFormScreen(),
      ),
      GoRoute(
        path: '/tenant/move-out/:requestId',
        builder: (BuildContext context, GoRouterState state) =>
            TenantMoveOutDetailScreen(
              requestId: state.pathParameters['requestId']!,
            ),
      ),
      GoRoute(
        path: '/tenant/move-out',
        builder: (BuildContext context, GoRouterState state) =>
            const TenantMoveOutScreen(),
      ),
      GoRoute(
        path: '/tenant',
        builder: (BuildContext context, GoRouterState state) =>
            const TenantShell(),
      ),
    ],
  );
}

String? _redirect(AppSession session, String location) {
  if (session.initializing) {
    return location == '/splash' ? null : '/splash';
  }

  final UserProfile? profile = session.profile;

  // ---- Not signed in: public + registration routes only ----
  if (profile == null) {
    const Set<String> publicRoutes = <String>{
      '/welcome',
      '/login',
      '/forgot-password',
    };
    if (location == '/splash') return '/welcome';
    if (publicRoutes.contains(location)) return null;

    // A pending OAuth/registration draft must win over the role-selection
    // route so the callback resumes on the password step (even after cold start).
    if (session.draftRole != null && session.draftEmail != null) {
      if (location == '/register/password') return null;
      if (location == '/register/profile') {
        return session.draftPassword == null ? '/register/password' : null;
      }
      return '/register/password';
    }

    final bool isRoleRoute =
        location.startsWith('/register/') &&
        location != '/register/password' &&
        location != '/register/profile';
    if (isRoleRoute) return null;

    if (location == '/register/password') {
      return session.draftRole == null ? '/welcome' : null;
    }
    if (location == '/register/profile') {
      if (session.draftRole == null) return '/welcome';
      if (session.draftPassword == null) return '/register/password';
      return null;
    }
    return '/welcome';
  }

  // ---- Owner ----
  if (profile.isOwner) {
    if (!profile.onboardingCompleted) {
      return location == '/owner/onboarding' ? null : '/owner/onboarding';
    }
    if (location == '/owner' ||
        location == '/notifications' ||
        location == '/profile' ||
        (location.startsWith('/owner/') && location != '/owner/onboarding')) {
      return null;
    }
    return '/owner';
  }

  // ---- Tenant ----
  final TenantEnrollmentInfo? enrollment = session.enrollment;

  // Active tenant (demo tenant or approved enrollment).
  if (profile.onboardingCompleted && enrollment == null) {
    final bool tenantAppRoute =
        location == '/tenant' ||
        location == '/notifications' ||
        location == '/profile' ||
        location.startsWith('/tenant/payments/') ||
        location.startsWith('/tenant/incidents') ||
        location == '/tenant/room-condition' ||
        location.startsWith('/tenant/move-out');
    if (tenantAppRoute) return null;
    return '/tenant';
  }

  // Newly registered tenant, no enrollment request yet.
  if (enrollment == null) {
    if (location == '/tenant/join') return null;
    if (location == '/tenant/enrollment-info' &&
        session.invitationPreview != null) {
      return null;
    }
    return '/tenant/join';
  }

  // Pending owner verification.
  if (enrollment.status == TenantEnrollmentStatus.pending) {
    return location == '/tenant/enrollment-status'
        ? null
        : '/tenant/enrollment-status';
  }

  // Rejected: may view status or enter a new invitation code.
  if (location == '/tenant/enrollment-status' || location == '/tenant/join') {
    return null;
  }
  if (location == '/tenant/enrollment-info' &&
      session.invitationPreview != null) {
    return null;
  }
  return '/tenant/enrollment-status';
}
