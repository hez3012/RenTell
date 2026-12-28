import 'package:flutter/material.dart';

import '../../data/models/app_notification.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../utils/formatters.dart';

class NotificationTile extends StatelessWidget {
  const NotificationTile({super.key, required this.notification});

  final AppNotification notification;

  IconData get _icon => switch (notification.type) {
    AppNotificationType.payment => Icons.payments_outlined,
    AppNotificationType.moveOut => Icons.meeting_room_outlined,
    AppNotificationType.incident => Icons.report_problem_outlined,
    AppNotificationType.roomCondition => Icons.fact_check_outlined,
    AppNotificationType.enrollment => Icons.person_add_alt_1_outlined,
    AppNotificationType.system => Icons.notifications_none_rounded,
  };

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: AppColors.limeCream,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(_icon, size: 19, color: AppColors.forestDeep),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                notification.title,
                style: const TextStyle(
                  fontFamily: AppTypography.family,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                notification.body,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.bodySmall.copyWith(height: 1.35),
              ),
              const SizedBox(height: 4),
              Text(
                AppFormat.relative(notification.createdAt),
                style: const TextStyle(
                  fontFamily: AppTypography.family,
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        if (!notification.isRead)
          Container(
            margin: const EdgeInsets.only(top: 6, left: 6),
            width: 8,
            height: 8,
            decoration: const BoxDecoration(
              color: AppColors.olive,
              shape: BoxShape.circle,
            ),
          ),
      ],
    );
  }
}
