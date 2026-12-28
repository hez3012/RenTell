import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/app.dart';
import 'app/state/app_session.dart';
import 'core/config/app_config.dart';
import 'core/notifications/local_notification_service.dart';
import 'core/notifications/notification_sync_service.dart';
import 'data/repositories/mock/mock_auth_repository.dart';
import 'data/repositories/mock/mock_database.dart';
import 'data/repositories/supabase/supabase_auth_repository.dart';
import 'data/repositories/supabase/supabase_billing_repository.dart';
import 'data/repositories/supabase/supabase_occupancy_repository.dart';
import 'data/repositories/supabase/supabase_room_condition_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (AppConfig.useSupabase) {
    await Supabase.initialize(
      url: AppConfig.supabaseUrl,
      publishableKey: AppConfig.supabaseAnonKey,
      authOptions: const FlutterAuthClientOptions(
        authFlowType: AuthFlowType.pkce,
      ),
    );
    final SupabaseClient client = Supabase.instance.client;
    final AppSession session = AppSession(
      authRepository: SupabaseAuthRepository(client),
      demoMode: false,
    );

    // On-device local notifications (Huawei/no-GMS path). Best-effort setup.
    final LocalNotificationService localNotifications =
        LocalNotificationService();
    try {
      await localNotifications.initialize();
    } catch (_) {
      // Never block app startup if notification permission/plugin fails.
    }
    final NotificationSyncService notificationSync = NotificationSyncService(
      localNotifications: localNotifications,
      occupancyRepository: SupabaseOccupancyRepository(client),
      billingRepository: SupabaseBillingRepository(client),
      roomConditionRepository: SupabaseRoomConditionRepository(client),
    );
    String? syncedProfileId;
    session.addListener(() {
      final profile = session.profile;
      if (profile == null) {
        if (syncedProfileId != null) {
          syncedProfileId = null;
          unawaited(localNotifications.cancelAllPending());
        }
        return;
      }
      if (profile.id == syncedProfileId) return;
      syncedProfileId = profile.id;
      unawaited(notificationSync.syncFor(profile));
    });

    session.bootstrap();
    runApp(RenTellApp(session: session));
    return;
  }

  // Offline mock preview fallback when SUPABASE_URL / SUPABASE_ANON_KEY are
  // not provided at build time. Demo shortcuts exist only in this mode.
  final MockDatabase database = MockDatabase();
  final AppSession session = AppSession(
    authRepository: MockAuthRepository(database),
  );
  session.bootstrap();
  runApp(RenTellApp(session: session, database: database));
}
