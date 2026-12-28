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
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/info_row.dart';
import '../../../core/widgets/move_out_timeline.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../data/models/move_out_request.dart';
import '../../../data/repositories/occupancy_repository.dart';
import '../../../data/repositories/repository_exception.dart';

class TenantMoveOutDetailScreen extends StatefulWidget {
  const TenantMoveOutDetailScreen({super.key, required this.requestId});

  final String requestId;

  @override
  State<TenantMoveOutDetailScreen> createState() =>
      _TenantMoveOutDetailScreenState();
}

class _TenantMoveOutDetailData {
  const _TenantMoveOutDetailData({
    required this.request,
    required this.history,
  });

  final MoveOutRequest request;
  final List<MoveOutHistoryEntry> history;
}

class _TenantMoveOutDetailScreenState extends State<TenantMoveOutDetailScreen> {
  late Future<_TenantMoveOutDetailData> _future;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_TenantMoveOutDetailData> _load() async {
    final String? profileId = context.read<AppSession>().profile?.id;
    if (profileId == null) {
      throw const RepositoryException('Sign in again to view this request.');
    }
    final OccupancyRepository repo = context.read<OccupancyRepository>();
    final MoveOutRequest? request = await repo.getMoveOutRequestById(
      widget.requestId,
    );
    if (request == null || request.tenantProfileId != profileId) {
      throw const RepositoryException('Move-out request not found.');
    }
    final List<MoveOutHistoryEntry> history = await repo
        .getMoveOutHistoryForRequest(request.id);
    return _TenantMoveOutDetailData(request: request, history: history);
  }

  void _reload() {
    setState(() {
      _future = _load();
    });
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _withdraw(MoveOutRequest request) async {
    if (_busy) return;
    final bool confirmed = await showAppConfirmDialog(
      context,
      title: 'Withdraw move-out request?',
      message:
          'This withdraws your pending request for ${request.groupName} · ${request.roomLabel}. Your Owner will be notified and your membership stays active. You can submit a fresh request later if still eligible.',
      confirmLabel: 'Withdraw request',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    await _runAction(
      (String profileId) => context
          .read<OccupancyRepository>()
          .withdrawMoveOutRequest(request.id, tenantProfileId: profileId),
      'Move-out request withdrawn.',
    );
  }

  Future<void> _acknowledge(MoveOutRequest request) async {
    if (_busy) return;
    await _runAction(
      (String profileId) => context
          .read<OccupancyRepository>()
          .acknowledgeMoveOutSchedule(request.id, tenantProfileId: profileId),
      'Departure schedule acknowledged.',
    );
  }

  Future<void> _runAction(
    Future<MoveOutRequest> Function(String profileId) action,
    String successMessage,
  ) async {
    final String? profileId = context.read<AppSession>().profile?.id;
    if (profileId == null) {
      _snack('Sign in again to continue.');
      return;
    }
    setState(() => _busy = true);
    try {
      await action(profileId);
      if (!mounted) return;
      _reload();
      _snack(successMessage);
    } catch (error) {
      if (!mounted) return;
      _snack(
        error is RepositoryException
            ? error.message
            : 'Something went wrong. Please try again.',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Move-out request'),
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.pop(),
        ),
      ),
      body: FutureBuilder<_TenantMoveOutDetailData>(
        future: _future,
        builder:
            (
              BuildContext context,
              AsyncSnapshot<_TenantMoveOutDetailData> snapshot,
            ) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError || !snapshot.hasData) {
                return EmptyState(
                  icon: Icons.door_front_door_outlined,
                  title: 'Request not available',
                  message: snapshot.error?.toString() ?? 'This move-out request is not available for your account.',
                  action: AppButton(
                    label: 'Back',
                    onPressed: () => context.pop(),
                  ),
                );
              }
              final _TenantMoveOutDetailData data = snapshot.data!;
              final MoveOutRequest request = data.request;
              final bool isPending =
                  request.status == MoveOutStatus.pendingReview;
              final bool isApproved =
                  request.status == MoveOutStatus.approvedScheduled;
              final DateTime now = DateTime.now();
              final bool canAcknowledge =
                  isApproved &&
                  request.acknowledgedAt == null &&
                  now.isBefore(request.effectiveDepartureAt);
              final bool departurePassed =
                  isApproved && !now.isBefore(request.effectiveDepartureAt);

              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(request.groupName, style: AppTypography.display),
                    const SizedBox(height: 4),
                    Text(
                      '${request.roomLabel} · ${request.tenantName}',
                      style: AppTypography.bodyLarge.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    StatusPill(
                      label: request.status.label,
                      tone: moveOutTone(request.status),
                    ),
                    const SizedBox(height: 16),
                    AppCard(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: <Widget>[
                          InfoRow(
                            icon: Icons.event_outlined,
                            label: 'Requested departure',
                            value: AppFormat.dateTime(
                              request.requestedDepartureAt,
                            ),
                          ),
                          if (request.currentApprovedDepartureAt !=
                              null) ...<Widget>[
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 10),
                              child: Divider(height: 1),
                            ),
                            InfoRow(
                              icon: Icons.event_available_outlined,
                              label: 'Approved departure schedule',
                              value: AppFormat.dateTime(
                                request.effectiveDepartureAt,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              request.wasAdjusted
                                  ? 'Adjusted by the Owner from your original requested schedule. Your original request is preserved.'
                                  : 'Matches your original requested schedule.',
                              style: AppTypography.bodySmall.copyWith(
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                          if (request.reasonDisplay != null) ...<Widget>[
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 10),
                              child: Divider(height: 1),
                            ),
                            InfoRow(
                              icon: Icons.list_alt_outlined,
                              label: 'Reason for moving out',
                              value: request.reasonDisplay!,
                            ),
                          ],
                          if (request.message != null &&
                              request.message!.isNotEmpty) ...<Widget>[
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 10),
                              child: Divider(height: 1),
                            ),
                            InfoRow(
                              icon: Icons.chat_bubble_outline_rounded,
                              label: 'Your message to Owner',
                              value: request.message!,
                            ),
                          ],
                          if (request.decisionReason != null &&
                              request.decisionReason!.isNotEmpty) ...<Widget>[
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 10),
                              child: Divider(height: 1),
                            ),
                            InfoRow(
                              icon: Icons.notes_rounded,
                              label: request.status == MoveOutStatus.rejected
                                  ? 'Owner’s reason for rejection'
                                  : 'Owner’s note',
                              value: request.decisionReason!,
                            ),
                          ],
                          if (isApproved) ...<Widget>[
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 10),
                              child: Divider(height: 1),
                            ),
                            InfoRow(
                              icon: request.acknowledgedAt != null
                                  ? Icons.check_circle_outline_rounded
                                  : Icons.hourglass_empty_rounded,
                              label: 'Schedule acknowledgment',
                              value: request.acknowledgedAt != null
                                  ? 'Acknowledged ${AppFormat.dateTime(request.acknowledgedAt!)}'
                                  : 'Not yet acknowledged — your departure still proceeds on schedule.',
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (isPending) ...<Widget>[
                      const _StatusInfo(
                        icon: Icons.hourglass_top_rounded,
                        color: AppColors.warningBg,
                        iconColor: AppColors.warningText,
                        text: 'Pending Review — waiting for Owner review. Your membership stays active while pending. You may withdraw this request before the Owner decides.',
                      ),
                      const SizedBox(height: 14),
                      AppButton(
                        label: 'Withdraw request',
                        icon: Icons.undo_rounded,
                        variant: AppButtonVariant.danger,
                        expand: true,
                        isLoading: _busy,
                        onPressed: _busy ? null : () => _withdraw(request),
                      ),
                    ] else if (canAcknowledge) ...<Widget>[
                      _StatusInfo(
                        icon: request.wasAdjusted
                            ? Icons.event_repeat_rounded
                            : Icons.event_available_outlined,
                        color: AppColors.infoBg,
                        iconColor: AppColors.infoText,
                        text: request.wasAdjusted
                            ? 'The Owner approved an adjusted departure schedule. Please review the new date and time and acknowledge it. Acknowledgment is tracked separately from status; if you do not acknowledge, the approved departure still proceeds on schedule.'
                            : 'Your departure schedule is approved. Please acknowledge that you have reviewed it. Acknowledgment is tracked separately from status; if you do not acknowledge, the approved departure still proceeds on schedule.',
                      ),
                      const SizedBox(height: 14),
                      AppButton(
                        label: request.wasAdjusted
                            ? 'Acknowledge adjusted schedule'
                            : 'Acknowledge schedule',
                        icon: Icons.verified_outlined,
                        expand: true,
                        isLoading: _busy,
                        onPressed: _busy ? null : () => _acknowledge(request),
                      ),
                    ] else if (isApproved &&
                        request.acknowledgedAt != null) ...<Widget>[
                      _StatusInfo(
                        icon: Icons.verified_rounded,
                        color: AppColors.successBg,
                        iconColor: AppColors.successText,
                        text:
                            'Schedule acknowledged ${AppFormat.dateTime(request.acknowledgedAt!)}. Your membership stays active until the effective departure time; after that, the backend marks the request Completed.',
                      ),
                    ] else if (departurePassed) ...<Widget>[
                      const _StatusInfo(
                        icon: Icons.info_outline_rounded,
                        color: AppColors.surfaceVariant,
                        iconColor: AppColors.textSecondary,
                        text: 'The approved departure time has passed. Membership completion is processed by the backend scheduler.',
                      ),
                    ] else if (request.status ==
                        MoveOutStatus.rejected) ...<Widget>[
                      const _StatusInfo(
                        icon: Icons.info_outline_rounded,
                        color: AppColors.surfaceVariant,
                        iconColor: AppColors.textSecondary,
                        text: 'The Owner rejected this request with the written reason above. You remain an active member and may submit a fresh request from the Move-out requests screen if still eligible.',
                      ),
                    ] else if (request.status ==
                        MoveOutStatus.withdrawn) ...<Widget>[
                      const _StatusInfo(
                        icon: Icons.info_outline_rounded,
                        color: AppColors.surfaceVariant,
                        iconColor: AppColors.textSecondary,
                        text: 'You withdrew this request before the Owner decided. You remain an active member and may submit a fresh request later.',
                      ),
                    ] else if (request.status ==
                        MoveOutStatus.cancelled) ...<Widget>[
                      const _StatusInfo(
                        icon: Icons.info_outline_rounded,
                        color: AppColors.surfaceVariant,
                        iconColor: AppColors.textSecondary,
                        text: 'The Owner cancelled this approved request with the note above. You remain an active member and may submit a fresh request later.',
                      ),
                    ] else if (request.status ==
                        MoveOutStatus.expired) ...<Widget>[
                      const _StatusInfo(
                        icon: Icons.info_outline_rounded,
                        color: AppColors.surfaceVariant,
                        iconColor: AppColors.textSecondary,
                        text: 'The requested departure time passed before the Owner decided, so this request expired. You remain an active member and may submit a fresh request.',
                      ),
                    ] else ...<Widget>[
                      const _StatusInfo(
                        icon: Icons.info_outline_rounded,
                        color: AppColors.successBg,
                        iconColor: AppColors.successText,
                        text: 'This move-out request is completed. Its history is preserved.',
                      ),
                    ],
                    const SectionHeader(title: 'Timeline'),
                    AppCard(
                      padding: const EdgeInsets.all(16),
                      child: MoveOutTimeline(entries: data.history),
                    ),
                  ],
                ),
              );
            },
      ),
    );
  }
}

class _StatusInfo extends StatelessWidget {
  const _StatusInfo({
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
