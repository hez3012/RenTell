import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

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
import 'router/app_router.dart';
import 'state/app_session.dart';

class RenTellApp extends StatefulWidget {
  const RenTellApp({super.key, required this.session, required this.database});

  final AppSession session;
  final MockDatabase database;

  @override
  State<RenTellApp> createState() => _RenTellAppState();
}

class _RenTellAppState extends State<RenTellApp> {
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    _router = createAppRouter(widget.session);
  }

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AppSession>.value(value: widget.session),
        Provider<PropertyRepository>(
          create: (_) => MockPropertyRepository(widget.database),
        ),
        Provider<OccupancyRepository>(
          create: (_) => MockOccupancyRepository(widget.database),
        ),
        Provider<BillingRepository>(
          create: (_) => MockBillingRepository(widget.database),
        ),
        Provider<IncidentRepository>(
          create: (_) => MockIncidentRepository(widget.database),
        ),
        Provider<NotificationRepository>(
          create: (_) => MockNotificationRepository(widget.database),
        ),
        Provider<RoomConditionRepository>(
          create: (_) => MockRoomConditionRepository(widget.database),
        ),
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
