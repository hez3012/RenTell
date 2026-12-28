import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app/state/app_session.dart';
import '../../core/theme/app_colors.dart';
import '../../data/models/app_notification.dart';
import '../../data/repositories/notification_repository.dart';
import 'dashboard/tenant_dashboard_tab.dart';
import 'more/tenant_more_tab.dart';
import 'payments/tenant_payments_tab.dart';
import 'reports/tenant_reports_tab.dart';

class TenantShell extends StatefulWidget {
  const TenantShell({super.key});

  @override
  State<TenantShell> createState() => _TenantShellState();
}

class _TenantShellState extends State<TenantShell> {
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

  Future<void> _openNotifications() async {
    await context.push('/notifications');
    if (mounted) await _loadNotifications();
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
          TenantDashboardTab(
            profile: profile,
            notifications: _notifications,
            onBell: _openNotifications,
            onSoon: _comingSoon,
          ),
          TenantPaymentsTab(
            profile: profile,
            unreadCount: unread,
            onBell: _openNotifications,
            onSoon: _comingSoon,
          ),
          TenantReportsTab(
            profile: profile,
            unreadCount: unread,
            onBell: _openNotifications,
            onSoon: _comingSoon,
          ),
          TenantMoreTab(
            profile: profile,
            unreadCount: unread,
            onBell: _openNotifications,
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
                icon: Icon(Icons.account_balance_wallet_outlined),
                selectedIcon: Icon(Icons.account_balance_wallet_rounded),
                label: 'Payments',
              ),
              NavigationDestination(
                icon: Icon(Icons.campaign_outlined),
                selectedIcon: Icon(Icons.campaign_rounded),
                label: 'Reports',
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
