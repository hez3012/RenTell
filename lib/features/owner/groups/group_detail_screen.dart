import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/status_mappers.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../data/models/enrollment_request.dart';
import '../../../data/models/incident.dart';
import '../../../data/models/invitation.dart';
import '../../../data/models/occupancy_group.dart';
import '../../../data/models/occupancy_member.dart';
import '../../../data/models/property.dart';
import '../../../data/models/room.dart';
import '../../../data/models/room_condition.dart';
import '../../../data/repositories/incident_repository.dart';
import '../../../data/repositories/occupancy_repository.dart';
import '../../../data/repositories/property_repository.dart';
import '../../../data/repositories/repository_exception.dart';
import '../../../data/repositories/room_condition_repository.dart';

class GroupDetailScreen extends StatefulWidget {
  const GroupDetailScreen({super.key, required this.groupId});

  final String groupId;

  @override
  State<GroupDetailScreen> createState() => _GroupDetailScreenState();
}

class _GroupDetailData {
  const _GroupDetailData({
    required this.group,
    required this.room,
    required this.property,
    required this.members,
    required this.invitations,
    required this.requests,
    required this.unresolvedIncidents,
    required this.conditionUnacknowledged,
  });

  final OccupancyGroup group;
  final Room room;
  final Property property;
  final List<OccupancyMember> members;
  final List<Invitation> invitations;
  final List<EnrollmentRequest> requests;
  final int unresolvedIncidents;
  final bool conditionUnacknowledged;
}

StatusTone _groupTone(OccupancyStatus status) => switch (status) {
  OccupancyStatus.setup => StatusTone.warning,
  OccupancyStatus.active => StatusTone.success,
  OccupancyStatus.closed => StatusTone.neutral,
  OccupancyStatus.cancelled => StatusTone.danger,
};

String _initialsOf(String name) {
  return name
      .trim()
      .split(RegExp(r'\s+'))
      .take(2)
      .map((String p) => p.isEmpty ? '' : p[0].toUpperCase())
      .join();
}

class _GroupDetailScreenState extends State<GroupDetailScreen> {
  late Future<_GroupDetailData> _future;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_GroupDetailData> _load() async {
    final OccupancyRepository occupancyRepo = context
        .read<OccupancyRepository>();
    final PropertyRepository propertyRepo = context.read<PropertyRepository>();
    final IncidentRepository incidentRepo = context.read<IncidentRepository>();
    final RoomConditionRepository conditionRepo = context
        .read<RoomConditionRepository>();

    final OccupancyGroup? group = await occupancyRepo.getGroupById(
      widget.groupId,
    );
    if (group == null) {
      throw const RepositoryException('Occupancy group not found.');
    }
    final Room? room = await propertyRepo.getRoom(group.roomId);
    final Property? property = room == null
        ? null
        : await propertyRepo.getProperty(room.propertyId);
    if (room == null || property == null) {
      throw const RepositoryException('Room or property no longer exists.');
    }
    final List<OccupancyMember> members = await occupancyRepo
        .getMembersForGroup(group.id);
    final List<Invitation> invitations = await occupancyRepo
        .getInvitationsForGroup(group.id);
    final List<EnrollmentRequest> requests = await occupancyRepo
        .getEnrollmentRequestsForGroup(group.id);

    int unresolved = 0;
    final List<IncidentReport> incidents = await incidentRepo
        .getIncidentsForGroup(group.id);
    unresolved = incidents
        .where((IncidentReport i) => i.status != IncidentStatus.resolved)
        .length;

    final RoomConditionRecord? condition = await conditionRepo
        .getInitialRecordForGroup(group.id);
    final bool conditionPending =
        condition?.status == RoomConditionStatus.awaitingAcknowledgment;

    return _GroupDetailData(
      group: group,
      room: room,
      property: property,
      members: members,
      invitations: invitations,
      requests: requests,
      unresolvedIncidents: unresolved,
      conditionUnacknowledged: conditionPending,
    );
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _perform(
    Future<String?> Function() action, {
    bool popOnSuccess = false,
  }) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final String? message = await action();
      if (!mounted) return;
      if (popOnSuccess) {
        final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
        context.pop(true);
        if (message != null) {
          messenger.showSnackBar(SnackBar(content: Text(message)));
        }
        return;
      }
      final Future<_GroupDetailData> next = _load();
      setState(() {
        _future = next;
      });
      await next;
      if (message != null && mounted) _snack(message);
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

  Future<void> _generateInvitation() async {
    await _perform(() async {
      final Invitation invitation = await context
          .read<OccupancyRepository>()
          .generateInvitation(widget.groupId);
      return 'Invitation code generated: ${AppFormat.formatInvitationCode(invitation.code)}';
    });
  }

  Future<void> _copyCode(Invitation invitation) async {
    await Clipboard.setData(
      ClipboardData(text: AppFormat.formatInvitationCode(invitation.code)),
    );
    if (!mounted) return;
    _snack('Invitation code copied.');
  }

  Future<void> _revokeInvitation(Invitation invitation) async {
    final bool confirmed = await showAppConfirmDialog(
      context,
      title: 'Revoke invitation?',
      message:
          'The code ${AppFormat.formatInvitationCode(invitation.code)} will stop working immediately.',
      confirmLabel: 'Revoke',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    await _perform(() async {
      await context.read<OccupancyRepository>().revokeInvitation(invitation.id);
      return 'Invitation revoked.';
    });
  }

  Future<void> _reviewRequest(
    EnrollmentRequest request, {
    required bool accept,
    required OccupancyStatus groupStatus,
  }) async {
    final bool isSetupGroup = groupStatus == OccupancyStatus.setup;
    final bool confirmed = await showAppConfirmDialog(
      context,
      title: accept
          ? 'Accept enrollment request?'
          : 'Reject enrollment request?',
      message: accept
          ? (isSetupGroup
                ? 'Accept ${request.tenantName} as the Designated Tenant? This activates the occupancy group and marks the room as Occupied.'
                : 'Add ${request.tenantName} to this household as an Additional Tenant? They will see the group’s shared ledger and records.')
          : 'Reject ${request.tenantName}’s enrollment request? The invitation code stays used, so the tenant will need a new code from you.',
      confirmLabel: accept ? 'Accept' : 'Reject',
      destructive: !accept,
    );
    if (!confirmed || !mounted) return;
    await _perform(() async {
      await context.read<OccupancyRepository>().reviewEnrollmentRequest(
        request.id,
        accept: accept,
      );
      return accept
          ? '${request.tenantName} accepted.'
          : '${request.tenantName} rejected.';
    });
  }

  Future<void> _cancelSetup(_GroupDetailData data) async {
    final bool confirmed = await showAppConfirmDialog(
      context,
      title: 'Cancel setup group?',
      message:
          'This releases ${data.room.label}, revokes active invitations, and marks this setup as cancelled. History is preserved.',
      confirmLabel: 'Cancel setup',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    await _perform(() async {
      await context.read<OccupancyRepository>().cancelGroupSetup(
        widget.groupId,
      );
      return 'Setup cancelled — ${data.room.label} is available again.';
    }, popOnSuccess: true);
  }

  Future<void> _closeGroup(_GroupDetailData data) async {
    final List<Widget> warnings = <Widget>[];
    if (data.unresolvedIncidents > 0) {
      warnings.add(
        _WarningBox(
          '${data.unresolvedIncidents} unresolved incident report${data.unresolvedIncidents == 1 ? '' : 's'} will remain in history.',
        ),
      );
    }
    if (data.conditionUnacknowledged) {
      warnings.add(
        const _WarningBox(
          'The initial room condition is still awaiting acknowledgment and will be marked Unacknowledged (Closed).',
        ),
      );
    }
    final bool confirmed = await showAppConfirmDialog(
      context,
      title: 'Close occupancy group?',
      message:
          'Confirm that the entire household has vacated ${data.room.label}. This ends all registered memberships, releases the room, and stops reminders. Billing, incident, and room-condition records are preserved.',
      confirmLabel: 'Close group',
      destructive: true,
      extraContent: warnings,
    );
    if (!confirmed || !mounted) return;
    await _perform(() async {
      await context.read<OccupancyRepository>().closeOccupancyGroup(
        widget.groupId,
      );
      return 'Occupancy group closed — ${data.room.label} is available again.';
    }, popOnSuccess: true);
  }

  Future<void> _removeMember(
    OccupancyMember member,
    _GroupDetailData data,
  ) async {
    final bool confirmed = await showAppConfirmDialog(
      context,
      title: 'Remove member?',
      message:
          'Remove ${member.displayName} from ${data.group.groupName}? Their individual occupancy membership ends now. Shared billing and history are preserved.',
      confirmLabel: 'Remove member',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    await _perform(() async {
      await context.read<OccupancyRepository>().removeMember(member.id);
      return '${member.displayName} removed from the group.';
    });
  }

  Future<void> _replaceDesignatedTenant(_GroupDetailData data) async {
    final List<OccupancyMember> activeMembers = data.members
        .where((OccupancyMember m) => m.isActive)
        .toList();
    OccupancyMember? current;
    for (final OccupancyMember member in activeMembers) {
      if (member.membershipType == MemberType.designated) {
        current = member;
        break;
      }
    }
    final List<OccupancyMember> candidates = activeMembers
        .where((OccupancyMember m) => m.membershipType == MemberType.additional)
        .toList();
    if (current == null || candidates.isEmpty) return;
    final OccupancyMember leaving = current;

    final String? newId = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) => SimpleDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Replace Designated Tenant',
          style: AppTypography.h2.copyWith(fontSize: 18),
        ),
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Text(
              'Choose an active Additional Tenant to become the new Designated Tenant. ${leaving.displayName}’s membership will end.',
              style: AppTypography.bodySmall.copyWith(height: 1.4),
            ),
          ),
          for (final OccupancyMember candidate in candidates)
            SimpleDialogOption(
              onPressed: () => Navigator.of(dialogContext).pop(candidate.id),
              child: Row(
                children: <Widget>[
                  CircleAvatar(
                    radius: 15,
                    backgroundColor: AppColors.limeSoft,
                    child: Text(
                      _initialsOf(candidate.displayName),
                      style: const TextStyle(
                        fontFamily: AppTypography.family,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: AppColors.cyberInk,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      candidate.displayName,
                      style: AppTypography.title.copyWith(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          SimpleDialogOption(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text(
              'Cancel',
              style: TextStyle(
                fontFamily: AppTypography.family,
                fontWeight: FontWeight.w700,
                color: AppColors.olive,
              ),
            ),
          ),
        ],
      ),
    );
    if (newId == null || !mounted) return;
    final OccupancyMember replacement = candidates.firstWhere(
      (OccupancyMember m) => m.id == newId,
    );
    await _perform(() async {
      await context.read<OccupancyRepository>().replaceDesignatedTenant(
        groupId: widget.groupId,
        leavingMemberId: leaving.id,
        newDesignatedMemberId: replacement.id,
      );
      return '${replacement.displayName} is now the Designated Tenant. ${leaving.displayName}’s membership ended.';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Occupancy group'),
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.pop(),
        ),
      ),
      body: FutureBuilder<_GroupDetailData>(
        future: _future,
        builder:
            (BuildContext context, AsyncSnapshot<_GroupDetailData> snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError || !snapshot.hasData) {
                return EmptyState(
                  icon: Icons.groups_outlined,
                  title: 'Group not available',
                  message:
                      snapshot.error?.toString() ??
                      'This group no longer exists.',
                  action: AppButton(
                    label: 'Back',
                    onPressed: () => context.pop(),
                  ),
                );
              }
              return _buildContent(snapshot.data!);
            },
      ),
    );
  }

  Widget _buildContent(_GroupDetailData data) {
    final OccupancyGroup group = data.group;
    final bool isSetup = group.status == OccupancyStatus.setup;
    final bool isActive = group.status == OccupancyStatus.active;
    final List<OccupancyMember> activeMembers = data.members
        .where((OccupancyMember m) => m.isActive)
        .toList();
    final List<Invitation> activeInvitations = data.invitations
        .where((Invitation i) => i.status == InvitationStatus.active)
        .toList();
    final List<Invitation> historyInvitations = data.invitations
        .where((Invitation i) => i.status != InvitationStatus.active)
        .toList();
    final int pendingRequests = data.requests
        .where(
          (EnrollmentRequest r) => r.status == EnrollmentRequestStatus.pending,
        )
        .length;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(group.groupName, style: AppTypography.display),
          const SizedBox(height: 4),
          Text(
            '${data.property.name} · ${data.room.label}',
            style: AppTypography.bodyLarge.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 10),
          StatusPill(label: group.status.label, tone: _groupTone(group.status)),
          const SizedBox(height: 12),
          if (isSetup)
            _InfoBox(
              'Room is reserved while this setup group waits for its first Designated Tenant. Generate an invitation code and share it with the tenant.',
            )
          else if (isActive)
            const _InfoBox(
              'Shared billing ledger is active. All authorized members see the same room-level payments and balances.',
            )
          else
            const _InfoBox(
              'This group is closed. Its history is preserved and read-only.',
            ),
          const SizedBox(height: 16),
          AppCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const Text(
                            'MONTHLY RENT',
                            style: TextStyle(
                              fontFamily: AppTypography.family,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.0,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            AppFormat.peso(group.monthlyRentCentavos),
                            style: AppTypography.money(
                              size: 19,
                              weight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const Text(
                            'DUE DAY',
                            style: TextStyle(
                              fontFamily: AppTypography.family,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.0,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Every ${AppFormat.ordinal(group.dueDay)}',
                            style: AppTypography.title.copyWith(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  'Billing periods are generated automatically once the group is active.',
                  style: AppTypography.bodySmall.copyWith(fontSize: 11.5),
                ),
              ],
            ),
          ),
          SectionHeader(title: 'Members (${activeMembers.length})'),
          if (activeMembers.isEmpty)
            AppCard(
              padding: const EdgeInsets.all(14),
              child: Text(
                'No registered members yet. Share an invitation code or accept an enrollment request.',
                style: AppTypography.bodySmall,
              ),
            )
          else
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: <Widget>[
                  for (int i = 0; i < data.members.length; i++) ...<Widget>[
                    if (i > 0) const Divider(height: 1),
                    _MemberRow(
                      member: data.members[i],
                      onRemove:
                          isActive &&
                              data.members[i].isActive &&
                              data.members[i].membershipType ==
                                  MemberType.additional
                          ? () => _removeMember(data.members[i], data)
                          : null,
                    ),
                  ],
                ],
              ),
            ),
          if (isActive &&
              activeMembers.any(
                (OccupancyMember m) =>
                    m.membershipType == MemberType.designated,
              ) &&
              activeMembers.any(
                (OccupancyMember m) =>
                    m.membershipType == MemberType.additional,
              )) ...<Widget>[
            const SizedBox(height: 10),
            AppButton(
              label: 'Replace Designated Tenant',
              icon: Icons.swap_horiz_rounded,
              variant: AppButtonVariant.secondary,
              expand: true,
              onPressed: _busy ? null : () => _replaceDesignatedTenant(data),
            ),
            const SizedBox(height: 6),
            Text(
              'Ends the current Designated Tenant’s membership and promotes an active Additional Tenant in the same atomic step.',
              style: AppTypography.bodySmall.copyWith(height: 1.45),
            ),
          ],
          const SectionHeader(title: 'Invitations'),
          if (activeInvitations.isNotEmpty)
            for (final Invitation invitation in activeInvitations) ...<Widget>[
              _ActiveInvitationCard(
                invitation: invitation,
                busy: _busy,
                onCopy: () => _copyCode(invitation),
                onRevoke: () => _revokeInvitation(invitation),
              ),
              const SizedBox(height: 10),
            ]
          else
            AppCard(
              padding: const EdgeInsets.all(14),
              child: Text(
                'No active invitation. Generate one to share a code with a tenant.',
                style: AppTypography.bodySmall,
              ),
            ),
          if (isSetup || isActive) ...<Widget>[
            const SizedBox(height: 2),
            AppButton(
              label: isSetup && activeInvitations.isNotEmpty
                  ? 'Regenerate invitation code'
                  : 'Generate invitation code',
              icon: Icons.key_rounded,
              expand: true,
              isLoading: _busy,
              onPressed: _busy ? null : _generateInvitation,
            ),
            const SizedBox(height: 8),
            Text(
              isSetup
                  ? 'A setup group has at most one active invitation at a time. Regenerating revokes the previous code. Invitations expire after 7 days.'
                  : 'An active group can have multiple active invitations (each single-use) for additional household members. Invitations expire after 7 days.',
              style: AppTypography.bodySmall.copyWith(height: 1.45),
            ),
          ],
          if (historyInvitations.isNotEmpty) ...<Widget>[
            const SizedBox(height: 14),
            Text(
              'Invitation history',
              style: AppTypography.title.copyWith(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: <Widget>[
                  for (
                    int i = 0;
                    i < historyInvitations.length;
                    i++
                  ) ...<Widget>[
                    if (i > 0) const Divider(height: 1),
                    _InvitationHistoryRow(invitation: historyInvitations[i]),
                  ],
                ],
              ),
            ),
          ],
          SectionHeader(
            title: 'Enrollment requests ($pendingRequests pending)',
          ),
          if (data.requests.isEmpty)
            AppCard(
              padding: const EdgeInsets.all(14),
              child: Text(
                'No enrollment requests yet. Once a tenant uses a valid invitation code and submits their request, it will appear here for review.',
                style: AppTypography.bodySmall,
              ),
            )
          else
            for (final EnrollmentRequest request in data.requests) ...<Widget>[
              _EnrollmentRequestCard(
                request: request,
                canReview:
                    request.status == EnrollmentRequestStatus.pending &&
                    (isSetup || isActive),
                busy: _busy,
                onAccept: () => _reviewRequest(
                  request,
                  accept: true,
                  groupStatus: group.status,
                ),
                onReject: () => _reviewRequest(
                  request,
                  accept: false,
                  groupStatus: group.status,
                ),
              ),
              const SizedBox(height: 10),
            ],
          if (isSetup) ...<Widget>[
            const SizedBox(height: 14),
            AppButton(
              label: 'Cancel occupancy group setup',
              icon: Icons.cancel_outlined,
              variant: AppButtonVariant.danger,
              expand: true,
              onPressed: _busy ? null : () => _cancelSetup(data),
            ),
            const SizedBox(height: 8),
            Text(
              'Releases ${data.room.label} and revokes active invitations. History is preserved.',
              style: AppTypography.bodySmall.copyWith(height: 1.45),
            ),
          ] else if (isActive) ...<Widget>[
            const SizedBox(height: 14),
            AppButton(
              label: 'Close occupancy group',
              icon: Icons.door_front_door_outlined,
              variant: AppButtonVariant.danger,
              expand: true,
              onPressed: _busy ? null : () => _closeGroup(data),
            ),
            const SizedBox(height: 8),
            Text(
              'Confirms the entire household has vacated ${data.room.label}. Ends all memberships, releases the room, and stops reminders; history is preserved.',
              style: AppTypography.bodySmall.copyWith(height: 1.45),
            ),
          ],
        ],
      ),
    );
  }
}

class _InfoBox extends StatelessWidget {
  const _InfoBox(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surfaceVariant,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        message,
        style: AppTypography.bodySmall.copyWith(height: 1.45),
      ),
    );
  }
}

class _WarningBox extends StatelessWidget {
  const _WarningBox(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.warningBg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        message,
        style: const TextStyle(
          fontFamily: AppTypography.family,
          fontSize: 12,
          height: 1.4,
          fontWeight: FontWeight.w600,
          color: AppColors.warningText,
        ),
      ),
    );
  }
}

class _MemberRow extends StatelessWidget {
  const _MemberRow({required this.member, this.onRemove});

  final OccupancyMember member;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final bool designated = member.membershipType == MemberType.designated;
    final bool active = member.isActive;
    final String roleLabel = active
        ? (designated ? 'Designated Tenant' : 'Additional Tenant')
        : (designated
              ? 'Former Designated Tenant'
              : 'Former Additional Tenant');
    final String initials = _initialsOf(member.displayName);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: <Widget>[
          CircleAvatar(
            radius: 18,
            backgroundColor: AppColors.limeSoft,
            child: Text(
              initials.isEmpty ? '?' : initials,
              style: const TextStyle(
                fontFamily: AppTypography.family,
                fontSize: 12,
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
                Text(
                  member.displayName,
                  style: AppTypography.title.copyWith(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  member.leftAt == null
                      ? 'Joined ${AppFormat.date(member.joinedAt)}'
                      : 'Joined ${AppFormat.date(member.joinedAt)} · Left ${AppFormat.date(member.leftAt!)}',
                  style: AppTypography.bodySmall.copyWith(fontSize: 11.5),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: !active
                  ? AppColors.surfaceVariant
                  : designated
                  ? AppColors.limeCream
                  : AppColors.surfaceVariant,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              roleLabel,
              style: TextStyle(
                fontFamily: AppTypography.family,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: active && designated
                    ? AppColors.forestDeep
                    : AppColors.textSecondary,
              ),
            ),
          ),
          if (onRemove != null) ...<Widget>[
            const SizedBox(width: 2),
            IconButton(
              tooltip: 'Remove member',
              onPressed: onRemove,
              style: IconButton.styleFrom(
                minimumSize: const Size(34, 34),
                padding: EdgeInsets.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              icon: const Icon(
                Icons.person_remove_outlined,
                size: 19,
                color: AppColors.dangerText,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ActiveInvitationCard extends StatelessWidget {
  const _ActiveInvitationCard({
    required this.invitation,
    required this.busy,
    required this.onCopy,
    required this.onRevoke,
  });

  final Invitation invitation;
  final bool busy;
  final VoidCallback onCopy;
  final VoidCallback onRevoke;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  AppFormat.formatInvitationCode(invitation.code),
                  style: const TextStyle(
                    fontFamily: AppTypography.family,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.6,
                    color: AppColors.forestDeep,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Expires ${AppFormat.date(invitation.expiresAt)} · single-use · 7-day validity',
                  style: AppTypography.bodySmall.copyWith(fontSize: 11.5),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Copy code',
            onPressed: onCopy,
            icon: const Icon(
              Icons.copy_rounded,
              size: 20,
              color: AppColors.olive,
            ),
          ),
          IconButton(
            tooltip: 'Revoke code',
            onPressed: busy ? null : onRevoke,
            icon: const Icon(
              Icons.block_outlined,
              size: 20,
              color: AppColors.dangerText,
            ),
          ),
        ],
      ),
    );
  }
}

class _InvitationHistoryRow extends StatelessWidget {
  const _InvitationHistoryRow({required this.invitation});

  final Invitation invitation;

  @override
  Widget build(BuildContext context) {
    String detail;
    if (invitation.status == InvitationStatus.used) {
      detail =
          'Used by ${invitation.usedByName ?? 'a tenant'}'
          '${invitation.usedAt != null ? ' · ${AppFormat.date(invitation.usedAt!)}' : ''}';
    } else if (invitation.status == InvitationStatus.revoked) {
      detail =
          'Revoked${invitation.revokedAt != null ? ' · ${AppFormat.date(invitation.revokedAt!)}' : ''}';
    } else {
      detail = 'Expired ${AppFormat.date(invitation.expiresAt)}';
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  AppFormat.formatInvitationCode(invitation.code),
                  style: const TextStyle(
                    fontFamily: AppTypography.family,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.0,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  detail,
                  style: AppTypography.bodySmall.copyWith(fontSize: 11.5),
                ),
              ],
            ),
          ),
          StatusPill(
            label: invitation.status.label,
            tone: invitationTone(invitation.status),
          ),
        ],
      ),
    );
  }
}

class _EnrollmentRequestCard extends StatelessWidget {
  const _EnrollmentRequestCard({
    required this.request,
    required this.canReview,
    required this.busy,
    required this.onAccept,
    required this.onReject,
  });

  final EnrollmentRequest request;
  final bool canReview;
  final bool busy;
  final VoidCallback onAccept;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) {
    final String initials = request.tenantName
        .trim()
        .split(RegExp(r'\s+'))
        .take(2)
        .map((String p) => p.isEmpty ? '' : p[0].toUpperCase())
        .join();
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              CircleAvatar(
                radius: 19,
                backgroundColor: AppColors.limeCream,
                child: Text(
                  initials.isEmpty ? '?' : initials,
                  style: const TextStyle(
                    fontFamily: AppTypography.family,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.forestDeep,
                  ),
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
                    Text(request.tenantEmail, style: AppTypography.bodySmall),
                    const SizedBox(height: 2),
                    Text(
                      'Submitted ${AppFormat.dateTime(request.createdAt)}',
                      style: AppTypography.bodySmall.copyWith(fontSize: 11.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusPill(
                label: request.status.label,
                tone: enrollmentRequestTone(request.status),
              ),
            ],
          ),
          if (request.message != null &&
              request.message!.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.surfaceVariant,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '“${request.message!}”',
                style: AppTypography.bodySmall.copyWith(height: 1.45),
              ),
            ),
          ],
          if (canReview) ...<Widget>[
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                Expanded(
                  child: AppButton(
                    label: 'Reject',
                    variant: AppButtonVariant.secondary,
                    onPressed: busy ? null : onReject,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: AppButton(
                    label: 'Accept',
                    onPressed: busy ? null : onAccept,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
