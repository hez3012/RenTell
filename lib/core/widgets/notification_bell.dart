import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

/// Notification bell with unread badge (works on light and dark surfaces).
class NotificationBell extends StatelessWidget {
  const NotificationBell({
    super.key,
    required this.unreadCount,
    this.onTap,
    this.onDark = false,
  });

  final int unreadCount;
  final VoidCallback? onTap;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final Color iconColor = onDark
        ? AppColors.limeCream
        : AppColors.textPrimary;
    return Stack(
      clipBehavior: Clip.none,
      children: <Widget>[
        IconButton(
          onPressed: onTap,
          tooltip: 'Notifications',
          icon: Icon(Icons.notifications_none_rounded, color: iconColor),
        ),
        if (unreadCount > 0)
          Positioned(
            right: 4,
            top: 4,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
              decoration: BoxDecoration(
                color: AppColors.limeNeon,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: onDark ? AppColors.cyberInk : AppColors.surface,
                  width: 1.5,
                ),
              ),
              alignment: Alignment.center,
              child: Text(
                unreadCount > 9 ? '9+' : '$unreadCount',
                style: const TextStyle(
                  fontFamily: AppTypography.family,
                  fontSize: 10,
                  height: 1.1,
                  fontWeight: FontWeight.w800,
                  color: AppColors.cyberInk,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
