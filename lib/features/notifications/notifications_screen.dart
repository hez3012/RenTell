import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app/state/app_session.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/notification_tile.dart';
import '../../data/models/app_notification.dart';
import '../../data/repositories/notification_repository.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<AppNotification> _items = <AppNotification>[];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final profile = context.read<AppSession>().profile;
    if (profile == null) {
      setState(() => _loading = false);
      return;
    }
    final List<AppNotification> items = await context
        .read<NotificationRepository>()
        .getNotificationsFor(profile);
    if (!mounted) return;
    setState(() {
      _items = items;
      _loading = false;
    });
  }

  Future<void> _markRead(AppNotification notification) async {
    if (notification.isRead) return;
    final profile = context.read<AppSession>().profile;
    if (profile == null) return;
    await context.read<NotificationRepository>().markNotificationRead(
      notification.id,
    );
    if (!mounted) return;
    setState(() {
      _items = _items
          .map(
            (AppNotification n) =>
                n.id == notification.id ? n.copyWith(isRead: true) : n,
          )
          .toList();
    });
  }

  Future<void> _markAllRead() async {
    final profile = context.read<AppSession>().profile;
    if (profile == null) return;
    await context.read<NotificationRepository>().markAllNotificationsRead(
      profile,
    );
    if (!mounted) return;
    setState(() {
      _items = _items
          .map((AppNotification n) => n.copyWith(isRead: true))
          .toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    final int unread = _items.where((AppNotification n) => !n.isRead).length;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Notifications'),
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.pop(),
        ),
        actions: <Widget>[
          if (unread > 0)
            TextButton(
              onPressed: _markAllRead,
              style: TextButton.styleFrom(foregroundColor: AppColors.olive),
              child: const Text(
                'Mark all read',
                style: TextStyle(
                  fontFamily: AppTypography.family,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty
          ? EmptyState(
              icon: Icons.notifications_none_rounded,
              title: 'No notifications yet',
              message: 'Payment reminders, move-out updates, incident changes, and room-condition notices will appear here.',
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
              children: <Widget>[
                Text(
                  unread > 0
                      ? '$unread unread notification${unread == 1 ? '' : 's'}'
                      : 'All caught up',
                  style: AppTypography.bodySmall,
                ),
                const SizedBox(height: 12),
                AppCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 4,
                  ),
                  child: Column(
                    children: <Widget>[
                      for (int i = 0; i < _items.length; i++) ...<Widget>[
                        if (i > 0) const Divider(height: 1),
                        InkWell(
                          onTap: () => _markRead(_items[i]),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            child: NotificationTile(notification: _items[i]),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}
