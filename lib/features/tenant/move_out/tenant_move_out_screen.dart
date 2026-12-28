import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app/state/app_session.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/status_mappers.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../data/models/move_out_request.dart';
import '../../../data/models/occupancy_group.dart';
import '../../../data/models/occupancy_member.dart';
import '../../../data/repositories/occupancy_repository.dart';

class TenantMoveOutScreen extends StatefulWidget {
  const TenantMoveOutScreen({super.key});

  @override
  State<TenantMoveOutScreen> createState() => _TenantMoveOutScreenState();
}

class _TenantMoveOutData {
  const _TenantMoveOutData({
    this.group,
    this.viewer,
    this.requests = const <MoveOutRequest>[],
  });

  final OccupancyGroup? group;
  final OccupancyMember? viewer;
  final List<MoveOutRequest> requests;
}

class _TenantMoveOutScreenState extends State<TenantMoveOutScreen> {
  late Future<_TenantMoveOutData> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_TenantMoveOutData> _load() async {
    final String? profileId = context.read<AppSession>().profile?.id;
    if (profileId == null) return const _TenantMoveOutData();
    final OccupancyRepository occupancyRepo = context
        .read<OccupancyRepository>();
    final OccupancyGroup? group = await occupancyRepo.getActiveGroupForTenant(
      profileId,
    );
    if (group == null) return const _TenantMoveOutData();
    final List<OccupancyMember> members = await occupancyRepo
        .getMembersForGroup(group.id);
    OccupancyMember? viewer;
    for (final OccupancyMember member in members) {
      if (member.tenantProfileId == profileId && member.isActive) {
        viewer = member;
        break;
      }
    }
    final List<MoveOutRequest> requests = await occupancyRepo
        .getMoveOutRequestsForTenant(
          groupId: group.id,
          tenantProfileId: profileId,
        );
    requests.sort((MoveOutRequest a, MoveOutRequest b) {
      if (a.isOutstanding != b.isOutstanding) {
        return a.isOutstanding ? -1 : 1;
      }
      return b.requestedDepartureAt.compareTo(a.requestedDepartureAt);
    });
    return _TenantMoveOutData(group: group, viewer: viewer, requests: requests);
  }

  void _reload() {
    setState(() {
      _future = _load();
    });
  }

  Future<void> _newRequest() async {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final bool? submitted = await context.push<bool>('/tenant/move-out/new');
    if (submitted == true && mounted) {
      _reload();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Move-out request submitted for Owner review.'),
          ),
        );
    }
  }

  Future<void> _open(MoveOutRequest request) async {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    await context.push('/tenant/move-out/${request.id}');
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Move-out requests'),
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.pop(),
        ),
      ),
      body: FutureBuilder<_TenantMoveOutData>(
        future: _future,
        builder: (BuildContext context, AsyncSnapshot<_TenantMoveOutData> snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return EmptyState(
              icon: Icons.door_front_door_outlined,
              title: 'Move-out requests unavailable',
              message:
                  snapshot.error?.toString() ??
                  'Your move-out requests could not be loaded.',
              action: AppButton(
                label: 'Back',
                variant: AppButtonVariant.secondary,
                onPressed: () => context.pop(),
              ),
            );
          }
          final _TenantMoveOutData data = snapshot.data!;
          final OccupancyGroup? group = data.group;
          final OccupancyMember? viewer = data.viewer;
          if (group == null) {
            return EmptyState(
              icon: Icons.door_front_door_outlined,
              title: 'No active occupancy group',
              message: 'Move-out requests are available once your occupancy group is active.',
              action: AppButton(
                label: 'Back',
                variant: AppButtonVariant.secondary,
                onPressed: () => context.pop(),
              ),
            );
          }
          final bool isAdditional =
              viewer?.isActive == true &&
              viewer?.membershipType == MemberType.additional;
          MoveOutRequest? outstanding;
          for (final MoveOutRequest request in data.requests) {
            if (request.isOutstanding) {
              outstanding = request;
              break;
            }
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
            children: <Widget>[
              Text(
                '${group.groupName} · ${group.roomLabel}',
                style: AppTypography.bodyLarge.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Moving out ends your individual membership only. Your account and historical records are kept, and shared billing remains visible to the household.',
                style: AppTypography.bodySmall.copyWith(height: 1.45),
              ),
              const SizedBox(height: 14),
              if (!isAdditional)
                const _InfoBanner(
                  icon: Icons.info_outline_rounded,
                  color: AppColors.surfaceVariant,
                  iconColor: AppColors.textSecondary,
                  text: 'As the Designated Tenant, you cannot submit a move-out request. Coordinate with your Owner if you need to end your occupancy; the Owner handles Designated Tenant departures.',
                )
              else if (outstanding != null)
                _InfoBanner(
                  icon: Icons.hourglass_top_rounded,
                  color: AppColors.warningBg,
                  iconColor: AppColors.warningText,
                  text:
                      'You already have an outstanding move-out request (${outstanding.status.label}). It must be resolved before you can submit another.',
                )
              else ...<Widget>[
                AppButton(
                  label: 'Request move-out',
                  icon: Icons.door_front_door_outlined,
                  expand: true,
                  onPressed: _newRequest,
                ),
                const SizedBox(height: 8),
                Text(
                  'You may have one outstanding request at a time. Pending requests can be withdrawn before the Owner decides.',
                  style: AppTypography.bodySmall.copyWith(height: 1.45),
                ),
              ],
              SectionHeader(title: 'Your requests (${data.requests.length})'),
              if (data.requests.isEmpty)
                AppCard(
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    isAdditional
                        ? 'No move-out requests yet. If you plan to leave, submit a request so your Owner can review and schedule your departure.'
                        : 'No move-out requests are associated with your account.',
                    style: AppTypography.bodySmall.copyWith(height: 1.45),
                  ),
                )
              else
                for (final MoveOutRequest request in data.requests) ...<Widget>[
                  _MoveOutRequestCard(
                    request: request,
                    onTap: () => _open(request),
                  ),
                  const SizedBox(height: 10),
                ],
            ],
          );
        },
      ),
    );
  }
}

class _MoveOutRequestCard extends StatelessWidget {
  const _MoveOutRequestCard({required this.request, required this.onTap});

  final MoveOutRequest request;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.limeCream,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  Icons.door_front_door_outlined,
                  size: 21,
                  color: AppColors.forestDeep,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '${request.groupName} · ${request.roomLabel}',
                      style: AppTypography.title.copyWith(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      request.status == MoveOutStatus.approvedScheduled
                          ? 'Approved departure: ${AppFormat.dateTime(request.effectiveDepartureAt)}'
                          : 'Requested departure: ${AppFormat.dateTime(request.requestedDepartureAt)}',
                      style: const TextStyle(
                        fontFamily: AppTypography.family,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    if (request.reasonDisplay != null) ...<Widget>[
                      const SizedBox(height: 2),
                      Text(
                        'Reason: ${request.reasonDisplay}',
                        style: AppTypography.bodySmall.copyWith(fontSize: 11.5),
                      ),
                    ],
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
          if (request.status == MoveOutStatus.approvedScheduled) ...<Widget>[
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Icon(
                  request.acknowledgedAt != null
                      ? Icons.verified_outlined
                      : Icons.priority_high_rounded,
                  size: 16,
                  color: request.acknowledgedAt != null
                      ? AppColors.successText
                      : AppColors.warningText,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    request.acknowledgedAt != null
                        ? 'Schedule acknowledged ${AppFormat.date(request.acknowledgedAt!)}'
                        : request.wasAdjusted
                        ? 'Adjusted schedule needs your acknowledgment'
                        : 'Awaiting your acknowledgment of the schedule',
                    style: TextStyle(
                      fontFamily: AppTypography.family,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: request.acknowledgedAt != null
                          ? AppColors.successText
                          : AppColors.warningText,
                    ),
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: AppColors.textSecondary,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _InfoBanner extends StatelessWidget {
  const _InfoBanner({
    required this.icon,
    required this.color,
    required this.iconColor,
    required this.text,
  });

  final IconData icon;
  final Color color;
  final Color iconColor;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 18, color: iconColor),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontFamily: AppTypography.family,
                fontSize: 12.5,
                height: 1.4,
                fontWeight: FontWeight.w600,
                color: iconColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
