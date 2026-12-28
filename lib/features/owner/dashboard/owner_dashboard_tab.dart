import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/status_mappers.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/brand_hero.dart';
import '../../../core/widgets/notification_bell.dart';
import '../../../core/widgets/notification_tile.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../data/models/app_notification.dart';
import '../../../data/models/billing.dart';
import '../../../data/models/move_out_request.dart';
import '../../../data/models/occupancy_group.dart';
import '../../../data/models/property.dart';
import '../../../data/models/user_profile.dart';
import '../../../data/repositories/billing_repository.dart';
import '../../../data/repositories/occupancy_repository.dart';
import '../../../data/repositories/property_repository.dart';

class OwnerDashboardTab extends StatefulWidget {
  const OwnerDashboardTab({
    super.key,
    required this.profile,
    required this.notifications,
    required this.onBell,
  });

  final UserProfile profile;
  final List<AppNotification> notifications;
  final VoidCallback onBell;

  @override
  State<OwnerDashboardTab> createState() => _OwnerDashboardTabState();
}

class _OwnerHomeData {
  const _OwnerHomeData({
    required this.properties,
    required this.groups,
    required this.periods,
    required this.moveOuts,
  });

  final List<Property> properties;
  final List<OccupancyGroup> groups;
  final List<BillingPeriod> periods;
  final List<MoveOutRequest> moveOuts;
}

class _OwnerDashboardTabState extends State<OwnerDashboardTab> {
  late Future<_OwnerHomeData> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<void> _openMoveOuts() async {
    await context.push('/owner/move-out-requests');
    if (mounted) {
      setState(() {
        _future = _load();
      });
    }
  }

  Future<_OwnerHomeData> _load() async {
    final propertyRepo = context.read<PropertyRepository>();
    final occupancyRepo = context.read<OccupancyRepository>();
    final billingRepo = context.read<BillingRepository>();
    final ownerId = widget.profile.id;

    final List<Property> properties = await propertyRepo.getProperties(ownerId);
    final List<OccupancyGroup> groups = await occupancyRepo.getGroupsForOwner(
      ownerId,
    );
    final List<BillingPeriod> periods = await billingRepo.getPeriodsForOwner(
      ownerId,
    );
    final List<MoveOutRequest> requests = await occupancyRepo
        .getMoveOutRequestsForOwner(ownerId);

    return _OwnerHomeData(
      properties: properties,
      groups: groups,
      periods: periods,
      moveOuts: requests,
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
      child: Column(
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
                                'OWNER DASHBOARD',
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
                    const SizedBox(height: 14),
                    Text(
                      'Here’s what’s happening across your properties today.',
                      style: TextStyle(
                        fontFamily: AppTypography.family,
                        fontSize: 13,
                        height: 1.4,
                        color: AppColors.limeCream.withValues(alpha: 0.72),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
            child: FutureBuilder<_OwnerHomeData>(
              future: _future,
              builder:
                  (
                    BuildContext context,
                    AsyncSnapshot<_OwnerHomeData> snapshot,
                  ) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: 48),
                        child: Center(child: CircularProgressIndicator()),
                      );
                    }
                    final _OwnerHomeData data = snapshot.data!;
                    final List<MoveOutRequest> pending =
                        data.moveOuts
                            .where(
                              (MoveOutRequest r) =>
                                  r.status == MoveOutStatus.pendingReview,
                            )
                            .toList()
                          ..sort(
                            (MoveOutRequest a, MoveOutRequest b) => a
                                .requestedDepartureAt
                                .compareTo(b.requestedDepartureAt),
                          );
                    final int outstanding = data.periods.fold<int>(
                      0,
                      (int sum, BillingPeriod p) =>
                          sum +
                          (p.status == PaymentStatus.fullyPaid
                              ? 0
                              : p.balanceCentavos),
                    );
                    final int activeGroups = data.groups
                        .where(
                          (OccupancyGroup g) =>
                              g.status == OccupancyStatus.active,
                        )
                        .length;

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: _StatCard(
                                icon: Icons.apartment_rounded,
                                label: 'Properties',
                                value: '${data.properties.length}',
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _StatCard(
                                icon: Icons.meeting_room_outlined,
                                label: 'Active groups',
                                value: '$activeGroups',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: _StatCard(
                                icon: Icons.payments_outlined,
                                label: 'Outstanding',
                                value: AppFormat.peso(outstanding),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _StatCard(
                                icon: Icons.pending_actions_rounded,
                                label: 'Pending requests',
                                value: '${pending.length}',
                              ),
                            ),
                          ],
                        ),
                        SectionHeader(
                          title: 'Pending move-out requests',
                          actionLabel: 'See all',
                          onAction: _openMoveOuts,
                        ),
                        if (pending.isEmpty)
                          AppCard(
                            padding: const EdgeInsets.all(14),
                            child: Text(
                              'No pending move-out requests. You’re all caught up.',
                              style: AppTypography.bodySmall,
                            ),
                          )
                        else
                          ...pending.map(
                            (MoveOutRequest request) => Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: _MoveOutCard(
                                request: request,
                                onTap: _openMoveOuts,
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
                    );
                  },
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: AppColors.limeCream,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 18, color: AppColors.olive),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontFamily: AppTypography.family,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: AppTypography.money(size: 21, weight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _MoveOutCard extends StatelessWidget {
  const _MoveOutCard({required this.request, required this.onTap});

  final MoveOutRequest request;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.warningBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.meeting_room_outlined,
              size: 20,
              color: AppColors.warningText,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  request.tenantName,
                  style: AppTypography.title.copyWith(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  '${request.groupName} · ${request.roomLabel}',
                  style: AppTypography.bodySmall,
                ),
                const SizedBox(height: 3),
                Text(
                  'Leaves ${AppFormat.dateTime(request.requestedDepartureAt)}',
                  style: const TextStyle(
                    fontFamily: AppTypography.family,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          StatusPill(
            label: request.status.label,
            tone: moveOutTone(request.status),
          ),
        ],
      ),
    );
  }
}
