import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/billing_period_card.dart';
import '../../../core/widgets/brand_hero.dart';
import '../../../core/widgets/notification_bell.dart';
import '../../../core/widgets/notification_tile.dart';
import '../../../core/widgets/section_header.dart';
import '../../../data/models/app_notification.dart';
import '../../../data/models/billing.dart';
import '../../../data/models/occupancy_group.dart';
import '../../../data/models/room_condition.dart';
import '../../../data/models/user_profile.dart';
import '../../../data/repositories/billing_repository.dart';
import '../../../data/repositories/occupancy_repository.dart';
import '../../../data/repositories/room_condition_repository.dart';

class TenantDashboardTab extends StatefulWidget {
  const TenantDashboardTab({
    super.key,
    required this.profile,
    required this.notifications,
    required this.onBell,
    required this.onSoon,
  });

  final UserProfile profile;
  final List<AppNotification> notifications;
  final VoidCallback onBell;
  final void Function(String label) onSoon;

  @override
  State<TenantDashboardTab> createState() => _TenantDashboardTabState();
}

class _TenantHomeData {
  const _TenantHomeData({
    required this.group,
    required this.periods,
    required this.condition,
  });

  final OccupancyGroup? group;
  final List<BillingPeriod> periods;
  final RoomConditionRecord? condition;
}

class _TenantDashboardTabState extends State<TenantDashboardTab> {
  late final Future<_TenantHomeData> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_TenantHomeData> _load() async {
    final occupancyRepo = context.read<OccupancyRepository>();
    final billingRepo = context.read<BillingRepository>();
    final conditionRepo = context.read<RoomConditionRepository>();

    final OccupancyGroup? group = await occupancyRepo.getActiveGroupForTenant(
      widget.profile.id,
    );
    if (group == null) {
      return const _TenantHomeData(
        group: null,
        periods: <BillingPeriod>[],
        condition: null,
      );
    }
    final List<BillingPeriod> periods = await billingRepo.getPeriodsForGroup(
      group.id,
    );
    final RoomConditionRecord? condition = await conditionRepo
        .getInitialRecordForGroup(group.id);
    return _TenantHomeData(
      group: group,
      periods: periods,
      condition: condition,
    );
  }

  @override
  Widget build(BuildContext context) {
    final int unread = widget.notifications
        .where((AppNotification n) => !n.isRead)
        .length;
    final String firstName = widget.profile.displayName.split(' ').first;

    return SingleChildScrollView(
      padding: EdgeInsets.zero,
      child: FutureBuilder<_TenantHomeData>(
        future: _future,
        builder: (BuildContext context, AsyncSnapshot<_TenantHomeData> snapshot) {
          final _TenantHomeData? data = snapshot.data;
          final OccupancyGroup? group = data?.group;
          final List<BillingPeriod> periods =
              data?.periods ?? const <BillingPeriod>[];
          final RoomConditionRecord? condition = data?.condition;

          final int balance = periods.fold<int>(
            0,
            (int sum, BillingPeriod p) =>
                sum + (p.balanceCentavos > 0 ? p.balanceCentavos : 0),
          );
          DateTime? nextDue;
          for (final BillingPeriod p in periods) {
            if (p.balanceCentavos > 0 &&
                (nextDue == null || p.dueDate.isBefore(nextDue))) {
              nextDue = p.dueDate;
            }
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              BrandHero(
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(28),
                ),
                padding: EdgeInsets.zero,
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 10, 12, 22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            CircleAvatar(
                              radius: 22,
                              backgroundColor: AppColors.limeSoft,
                              child: Text(
                                widget.profile.initials,
                                style: const TextStyle(
                                  fontFamily: AppTypography.family,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.cyberInk,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  const Text(
                                    'TENANT DASHBOARD',
                                    style: TextStyle(
                                      fontFamily: AppTypography.family,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 1.3,
                                      color: AppColors.limeNeon,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Hello, $firstName',
                                    style: const TextStyle(
                                      fontFamily: AppTypography.family,
                                      fontSize: 21,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.limeCream,
                                    ),
                                  ),
                                  if (group != null)
                                    Text(
                                      '${group.groupName} · ${group.roomLabel}',
                                      style: TextStyle(
                                        fontFamily: AppTypography.family,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                        color: AppColors.limeCream.withValues(
                                          alpha: 0.72,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            NotificationBell(
                              unreadCount: unread,
                              onDark: true,
                              onTap: widget.onBell,
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.06),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: AppColors.limeSoft.withValues(alpha: 0.22),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              const Text(
                                'SHARED BALANCE',
                                style: TextStyle(
                                  fontFamily: AppTypography.family,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.2,
                                  color: AppColors.limeSoft,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                AppFormat.peso(balance),
                                style: AppTypography.money(
                                  size: 30,
                                  weight: FontWeight.w800,
                                  color: AppColors.limeCream,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: <Widget>[
                                  Icon(
                                    Icons.schedule_rounded,
                                    size: 14,
                                    color: AppColors.limeCream.withValues(
                                      alpha: 0.7,
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  Expanded(
                                    child: Text(
                                      nextDue != null
                                          ? 'Next due ${AppFormat.date(nextDue)} · ${group?.groupName ?? ''}'
                                          : 'No outstanding balance right now',
                                      style: TextStyle(
                                        fontFamily: AppTypography.family,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w500,
                                        color: AppColors.limeCream.withValues(
                                          alpha: 0.74,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const SectionHeader(title: 'Quick actions', topPadding: 0),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: _QuickAction(
                            icon: Icons.receipt_long_outlined,
                            label: 'View ledger',
                            onTap: () => widget.onSoon('Shared ledger'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _QuickAction(
                            icon: Icons.campaign_outlined,
                            label: 'Report concern',
                            onTap: () => widget.onSoon('Report a concern'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _QuickAction(
                            icon: Icons.fact_check_outlined,
                            label: 'Room condition',
                            onTap: () => widget.onSoon('Room condition'),
                          ),
                        ),
                      ],
                    ),
                    if (condition != null &&
                        condition.status ==
                            RoomConditionStatus
                                .awaitingAcknowledgment) ...<Widget>[
                      const SectionHeader(title: 'Needs your action'),
                      AppCard(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: AppColors.warningBg,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: const Icon(
                                    Icons.fact_check_outlined,
                                    size: 19,
                                    color: AppColors.warningText,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    'Acknowledge room condition',
                                    style: AppTypography.title.copyWith(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Text(
                              '${condition.itemCount} items were recorded for ${condition.roomLabel}'
                              '${condition.publishedAt != null ? ' on ${AppFormat.date(condition.publishedAt!)}' : ''}. '
                              'Review the initial condition and acknowledge it.',
                              style: AppTypography.bodySmall.copyWith(
                                height: 1.45,
                              ),
                            ),
                            const SizedBox(height: 12),
                            AppButton(
                              label: 'Review & acknowledge',
                              expand: true,
                              onPressed: () => widget.onSoon(
                                'Room condition acknowledgment',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    SectionHeader(
                      title: 'Billing periods',
                      actionLabel: 'See all',
                      onAction: () => widget.onSoon('Payments'),
                    ),
                    if (snapshot.connectionState != ConnectionState.done)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 24),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (periods.isEmpty)
                      AppCard(
                        padding: const EdgeInsets.all(14),
                        child: Text(
                          'No billing periods yet.',
                          style: AppTypography.bodySmall,
                        ),
                      )
                    else
                      ...periods
                          .take(2)
                          .map(
                            (BillingPeriod p) => Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: BillingPeriodCard(
                                period: p,
                                onTap: () =>
                                    widget.onSoon('Billing period details'),
                              ),
                            ),
                          ),
                    SectionHeader(
                      title: 'Recent notifications',
                      actionLabel: 'View all',
                      onAction: widget.onBell,
                    ),
                    if (widget.notifications.isEmpty)
                      AppCard(
                        padding: const EdgeInsets.all(14),
                        child: Text(
                          'No notifications yet.',
                          style: AppTypography.bodySmall,
                        ),
                      )
                    else
                      AppCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 4,
                        ),
                        child: Column(
                          children: <Widget>[
                            for (
                              int i = 0;
                              i < widget.notifications.take(3).length;
                              i++
                            ) ...<Widget>[
                              if (i > 0) const Divider(height: 1),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                child: NotificationTile(
                                  notification: widget.notifications[i],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      onTap: onTap,
      child: Column(
        children: <Widget>[
          Container(
            width: 38,
            height: 38,
            decoration: const BoxDecoration(
              color: AppColors.limeCream,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 19, color: AppColors.olive),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: AppTypography.family,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}
