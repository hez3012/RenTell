import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/state/app_session.dart';
import '../../core/theme/app_colors.dart';
import '../../data/models/app_notification.dart';
import '../../data/repositories/notification_repository.dart';
import 'dashboard/owner_dashboard_tab.dart';
import 'more/owner_more_tab.dart';
import 'payments/owner_payments_tab.dart';
import 'properties/owner_properties_tab.dart';

class OwnerShell extends StatefulWidget {
  const OwnerShell({super.key});

  @override
  State<OwnerShell> createState() => _OwnerShellState();
}

class _OwnerShellState extends State<OwnerShell> {
  int _index = 0;
  List<AppNotification> _notifications = const <AppNotification>[];

  @override
  void initState() {
    super.initState();
    _loadNotifications();
  }

  Future<void> _loadNotifications() async {
    final profile = context.read<AppSession>().profile;
    if (profile == null) return;
    final repo = context.read<NotificationRepository>();
    final List<AppNotification> items = await repo.getNotificationsFor(profile);
    if (!mounted) return;
    setState(() => _notifications = items);
  }

  void _comingSoon(String label) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text('$label — coming in the next build step.')),
      );
  }

  @override
  Widget build(BuildContext context) {
    final profile = context.watch<AppSession>().profile;
    if (profile == null) return const SizedBox.shrink();

    final int unread = _notifications
        .where((AppNotification n) => !n.isRead)
        .length;

    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: <Widget>[
          OwnerDashboardTab(
            profile: profile,
            notifications: _notifications,
            onBell: () => _comingSoon('Notifications center'),
            onSoon: _comingSoon,
          ),
          OwnerPropertiesTab(
            unreadCount: unread,
            onBell: () => _comingSoon('Notifications center'),
            onSoon: _comingSoon,
          ),
          OwnerPaymentsTab(
            unreadCount: unread,
            onBell: () => _comingSoon('Notifications center'),
            onSoon: _comingSoon,
          ),
          OwnerMoreTab(
            profile: profile,
            unreadCount: unread,
            onBell: () => _comingSoon('Notifications center'),
            onSoon: _comingSoon,
          ),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.outline)),
        ),
        child: SafeArea(
          top: false,
          child: NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: (int i) => setState(() => _index = i),
            destinations: const <NavigationDestination>[
              NavigationDestination(
                icon: Icon(Icons.space_dashboard_outlined),
                selectedIcon: Icon(Icons.space_dashboard_rounded),
                label: 'Home',
              ),
              NavigationDestination(
                icon: Icon(Icons.apartment_outlined),
                selectedIcon: Icon(Icons.apartment_rounded),
                label: 'Properties',
              ),
              NavigationDestination(
                icon: Icon(Icons.payments_outlined),
                selectedIcon: Icon(Icons.payments_rounded),
                label: 'Payments',
              ),
              NavigationDestination(
                icon: Icon(Icons.grid_view_outlined),
                selectedIcon: Icon(Icons.grid_view_rounded),
                label: 'More',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
