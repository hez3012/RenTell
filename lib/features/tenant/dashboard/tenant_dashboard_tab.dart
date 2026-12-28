import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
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
import '../../../data/models/move_out_request.dart';
import '../../../data/models/occupancy_group.dart';
import '../../../data/models/occupancy_member.dart';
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
    required this.onSelectTab,
  });

  final UserProfile profile;
  final List<AppNotification> notifications;
  final VoidCallback onBell;
  final ValueChanged<int> onSelectTab;

  @override
  State<TenantDashboardTab> createState() => _TenantDashboardTabState();
}

class _TenantHomeData {
  const _TenantHomeData({
    required this.group,
    required this.membership,
    required this.periods,
    required this.condition,
    required this.requests,
  });

  final OccupancyGroup? group;
  final OccupancyMember? membership;
  final List<BillingPeriod> periods;
  final RoomConditionRecord? condition;
  final List<MoveOutRequest> requests;
}

class _TenantDashboardTabState extends State<TenantDashboardTab> {
  late Future<_TenantHomeData> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_TenantHomeData> _load() async {
    final OccupancyRepository occupancyRepo = context
        .read<OccupancyRepository>();
    final BillingRepository billingRepo = context.read<BillingRepository>();
    final RoomConditionRepository conditionRepo = context
        .read<RoomConditionRepository>();

    final OccupancyGroup? group = await occupancyRepo.getActiveGroupForTenant(
      widget.profile.id,
    );
    if (group == null) {
      return const _TenantHomeData(
        group: null,
        membership: null,
        periods: <BillingPeriod>[],
        condition: null,
        requests: <MoveOutRequest>[],
      );
    }
    final List<OccupancyMember> members = await occupancyRepo
        .getMembersForGroup(group.id);
    OccupancyMember? membership;
    for (final OccupancyMember member in members) {
      if (member.tenantProfileId == widget.profile.id && member.isActive) {
        membership = member;
        break;
      }
    }
    final List<BillingPeriod> periods = await billingRepo.getPeriodsForGroup(
      group.id,
    );
    final RoomConditionRecord? condition = await conditionRepo
        .getInitialRecordForGroup(group.id);
    final List<MoveOutRequest> requests = await occupancyRepo
        .getMoveOutRequestsForTenant(
          groupId: group.id,
          tenantProfileId: widget.profile.id,
        );
    return _TenantHomeData(
      group: group,
      membership: membership,
      periods: periods,
      condition: condition,
      requests: requests,
    );
  }

  void _reload() {
    setState(() {
      _future = _load();
    });
  }

  Future<void> _openRoomCondition() async {
    await context.push('/tenant/room-condition');
    if (mounted) _reload();
  }

  Future<void> _openReportConcern() async {
    final bool? created = await context.push<bool>('/tenant/incidents/new');
    if (created == true && mounted) {
      _reload();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Concern report submitted.')),
        );
    }
  }

  Future<void> _openPeriod(BillingPeriod period) async {
    await context.push('/tenant/payments/${period.id}');
    if (mounted) _reload();
  }

  Future<void> _openMoveOutDetail(MoveOutRequest request) async {
    await context.push('/tenant/move-out/${request.id}');
    if (mounted) _reload();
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
          final OccupancyMember? membership = data?.membership;
          final List<BillingPeriod> periods =
              data?.periods ?? const <BillingPeriod>[];
          final RoomConditionRecord? rawCondition = data?.condition;
          // Drafts are Owner-only and never surface to Tenants.
          final RoomConditionRecord? condition =
              rawCondition == null ||
                  rawCondition.status == RoomConditionStatus.draft
              ? null
              : rawCondition;
          final List<MoveOutRequest> requests =
              data?.requests ?? const <MoveOutRequest>[];

          MoveOutRequest? outstanding;
          for (final MoveOutRequest request in requests) {
            if (request.isOutstanding) {
              if (outstanding == null ||
                  (outstanding.status == MoveOutStatus.approvedScheduled &&
                      request.status == MoveOutStatus.pendingReview)) {
                outstanding = request;
              }
            }
          }

          final bool conditionAwaiting =
              condition?.status == RoomConditionStatus.awaitingAcknowledgment;
          final bool isDesignated =
              membership?.membershipType == MemberType.designated;
          final bool conditionNeedsAction = conditionAwaiting && isDesignated;
          final bool moveOutNeedsAction =
              outstanding != null &&
              (outstanding.status == MoveOutStatus.pendingReview ||
                  (outstanding.status == MoveOutStatus.approvedScheduled &&
                      outstanding.acknowledgedAt == null));
          final bool showUpdates = conditionAwaiting || outstanding != null;
          final String updateTitle = conditionNeedsAction || moveOutNeedsAction
              ? 'Needs your action'
              : 'Household updates';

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
                            onTap: () => widget.onSelectTab(1),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _QuickAction(
                            icon: Icons.campaign_outlined,
                            label: 'Report concern',
                            onTap: _openReportConcern,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _QuickAction(
                            icon: Icons.fact_check_outlined,
                            label: 'Room condition',
                            onTap: _openRoomCondition,
                          ),
                        ),
                      ],
                    ),
                    if (showUpdates) ...<Widget>[
                      SectionHeader(title: updateTitle),
                      if (conditionAwaiting && condition != null) ...<Widget>[
                        _DashboardActionCard(
                          icon: Icons.fact_check_outlined,
                          iconBackground: conditionNeedsAction
                              ? AppColors.warningBg
                              : AppColors.infoBg,
                          iconColor: conditionNeedsAction
                              ? AppColors.warningText
                              : AppColors.infoText,
                          title: conditionNeedsAction
                              ? 'Acknowledge room condition'
                              : 'Room condition awaiting acknowledgment',
                          description: conditionNeedsAction
                              ? '${condition.itemCount} items were recorded for ${condition.roomLabel}'
                                    '${condition.publishedAt != null ? ' on ${AppFormat.date(condition.publishedAt!)}' : ''}. '
                                    'Review the initial condition and acknowledge it. Acknowledged confirms review only; it does not establish responsibility for future damage or loss.'
                              : '${condition.itemCount} items were recorded for ${condition.roomLabel}. Only the Designated Tenant can acknowledge this record; you can still view the published details.',
                          buttonLabel: conditionNeedsAction
                              ? 'Review & acknowledge'
                              : 'View room condition',
                          variant: conditionNeedsAction
                              ? AppButtonVariant.primary
                              : AppButtonVariant.secondary,
                          onPressed: _openRoomCondition,
                        ),
                        const SizedBox(height: 12),
                      ],
                      if (outstanding != null) ...<Widget>[
                        _DashboardActionCard(
                          icon: Icons.door_front_door_outlined,
                          iconBackground:
                              outstanding.status ==
                                      MoveOutStatus.pendingReview ||
                                  outstanding.acknowledgedAt == null
                              ? AppColors.warningBg
                              : AppColors.successBg,
                          iconColor:
                              outstanding.status ==
                                      MoveOutStatus.pendingReview ||
                                  outstanding.acknowledgedAt == null
                              ? AppColors.warningText
                              : AppColors.successText,
                          title:
                              outstanding.status == MoveOutStatus.pendingReview
                              ? 'Move-out request pending review'
                              : outstanding.acknowledgedAt == null
                              ? 'Acknowledge departure schedule'
                              : 'Move-out scheduled',
                          description:
                              outstanding.status == MoveOutStatus.pendingReview
                              ? '${outstanding.groupName} · requested departure ${AppFormat.dateTime(outstanding.requestedDepartureAt)}. Waiting for Owner review; your membership stays active.'
                              : outstanding.acknowledgedAt == null
                              ? '${outstanding.wasAdjusted ? 'The Owner adjusted your departure to' : 'Your departure is approved for'} ${AppFormat.dateTime(outstanding.effectiveDepartureAt)}. Please review and acknowledge. Departure still proceeds on schedule if not acknowledged.'
                              : 'Approved departure ${AppFormat.dateTime(outstanding.effectiveDepartureAt)} · schedule acknowledged ${AppFormat.date(outstanding.acknowledgedAt!)}.',
                          buttonLabel:
                              outstanding.status == MoveOutStatus.pendingReview
                              ? 'View request'
                              : outstanding.acknowledgedAt == null
                              ? (outstanding.wasAdjusted
                                    ? 'Review & acknowledge'
                                    : 'Review schedule')
                              : 'View request',
                          variant:
                              outstanding.status ==
                                      MoveOutStatus.approvedScheduled &&
                                  outstanding.acknowledgedAt == null
                              ? AppButtonVariant.primary
                              : AppButtonVariant.secondary,
                          onPressed: () => _openMoveOutDetail(outstanding!),
                        ),
                        const SizedBox(height: 12),
                      ],
                    ],
                    SectionHeader(
                      title: 'Billing periods',
                      actionLabel: 'See all',
                      onAction: () => widget.onSelectTab(1),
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
                                onTap: () => _openPeriod(p),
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

class _DashboardActionCard extends StatelessWidget {
  const _DashboardActionCard({
    required this.icon,
    required this.iconBackground,
    required this.iconColor,
    required this.title,
    required this.description,
    required this.buttonLabel,
    required this.onPressed,
    this.variant = AppButtonVariant.primary,
  });

  final IconData icon;
  final Color iconBackground;
  final Color iconColor;
  final String title;
  final String description;
  final String buttonLabel;
  final VoidCallback onPressed;
  final AppButtonVariant variant;

  @override
  Widget build(BuildContext context) {
    return AppCard(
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
                  color: iconBackground,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 19, color: iconColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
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
            description,
            style: AppTypography.bodySmall.copyWith(height: 1.45),
          ),
          const SizedBox(height: 12),
          AppButton(
            label: buttonLabel,
            variant: variant,
            expand: true,
            onPressed: onPressed,
          ),
        ],
      ),
    );
  }
}
