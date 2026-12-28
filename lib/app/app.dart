import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/theme/app_theme.dart';
import '../data/repositories/billing_repository.dart';
import '../data/repositories/incident_repository.dart';
import '../data/repositories/mock/mock_billing_repository.dart';
import '../data/repositories/mock/mock_database.dart';
import '../data/repositories/mock/mock_incident_repository.dart';
import '../data/repositories/mock/mock_notification_repository.dart';
import '../data/repositories/mock/mock_occupancy_repository.dart';
import '../data/repositories/mock/mock_property_repository.dart';
import '../data/repositories/mock/mock_room_condition_repository.dart';
import '../data/repositories/notification_repository.dart';
import '../data/repositories/occupancy_repository.dart';
import '../data/repositories/property_repository.dart';
import '../data/repositories/room_condition_repository.dart';
import '../data/repositories/supabase/supabase_billing_repository.dart';
import '../data/repositories/supabase/supabase_incident_repository.dart';
import '../data/repositories/supabase/supabase_notification_repository.dart';
import '../data/repositories/supabase/supabase_occupancy_repository.dart';
import '../data/repositories/supabase/supabase_property_repository.dart';
import '../data/repositories/supabase/supabase_room_condition_repository.dart';
import 'router/app_router.dart';
import 'state/app_session.dart';

class RenTellApp extends StatefulWidget {
  const RenTellApp({super.key, required this.session, this.database});

  final AppSession session;

  /// When provided, the app runs on the offline mock repositories (preview and
  /// widget tests). When null, it uses the live Supabase repositories.
  final MockDatabase? database;

  @override
  State<RenTellApp> createState() => _RenTellAppState();
}

class _RenTellAppState extends State<RenTellApp> with WidgetsBindingObserver {
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _router = createAppRouter(widget.session);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(widget.session.refreshSession());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final MockDatabase? db = widget.database;
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AppSession>.value(value: widget.session),
        if (db != null) ...[
          Provider<PropertyRepository>(
            create: (_) => MockPropertyRepository(db),
          ),
          Provider<OccupancyRepository>(
            create: (_) => MockOccupancyRepository(db),
          ),
          Provider<BillingRepository>(create: (_) => MockBillingRepository(db)),
          Provider<IncidentRepository>(
            create: (_) => MockIncidentRepository(db),
          ),
          Provider<NotificationRepository>(
            create: (_) => MockNotificationRepository(db),
          ),
          Provider<RoomConditionRepository>(
            create: (_) => MockRoomConditionRepository(db),
          ),
        ] else ...[
          Provider<PropertyRepository>(
            create: (_) => SupabasePropertyRepository(Supabase.instance.client),
          ),
          Provider<OccupancyRepository>(
            create: (_) =>
                SupabaseOccupancyRepository(Supabase.instance.client),
          ),
          Provider<BillingRepository>(
            create: (_) => SupabaseBillingRepository(Supabase.instance.client),
          ),
          Provider<IncidentRepository>(
            create: (_) => SupabaseIncidentRepository(Supabase.instance.client),
          ),
          Provider<NotificationRepository>(
            create: (_) =>
                SupabaseNotificationRepository(Supabase.instance.client),
          ),
          Provider<RoomConditionRepository>(
            create: (_) =>
                SupabaseRoomConditionRepository(Supabase.instance.client),
          ),
        ],
      ],
      child: MaterialApp.router(
        title: 'RenTell',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        routerConfig: _router,
      ),
    );
  }
}
