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
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../data/models/occupancy_group.dart';
import '../../../data/models/occupancy_member.dart';
import '../../../data/models/room_condition.dart';
import '../../../data/repositories/occupancy_repository.dart';
import '../../../data/repositories/repository_exception.dart';
import '../../../data/repositories/room_condition_repository.dart';

class TenantRoomConditionScreen extends StatefulWidget {
  const TenantRoomConditionScreen({super.key});

  @override
  State<TenantRoomConditionScreen> createState() =>
      _TenantRoomConditionScreenState();
}

class _TenantRoomConditionData {
  const _TenantRoomConditionData({
    this.group,
    this.viewer,
    this.record,
    this.items = const <RoomConditionItem>[],
  });

  final OccupancyGroup? group;
  final OccupancyMember? viewer;
  final RoomConditionRecord? record;
  final List<RoomConditionItem> items;
}

class _TenantRoomConditionScreenState extends State<TenantRoomConditionScreen> {
  final TextEditingController _noteController = TextEditingController();
  late Future<_TenantRoomConditionData> _future;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<_TenantRoomConditionData> _load() async {
    final String? profileId = context.read<AppSession>().profile?.id;
    if (profileId == null) return const _TenantRoomConditionData();
    final OccupancyRepository occupancyRepo = context
        .read<OccupancyRepository>();
    final RoomConditionRepository conditionRepo = context
        .read<RoomConditionRepository>();
    final OccupancyGroup? group = await occupancyRepo.getActiveGroupForTenant(
      profileId,
    );
    if (group == null) return const _TenantRoomConditionData();
    final List<OccupancyMember> members = await occupancyRepo
        .getMembersForGroup(group.id);
    OccupancyMember? viewer;
    for (final OccupancyMember member in members) {
      if (member.tenantProfileId == profileId && member.isActive) {
        viewer = member;
        break;
      }
    }
    final RoomConditionRecord? fetched = await conditionRepo
        .getInitialRecordForGroup(group.id);
    // Drafts are Owner-only and must never be shown to Tenants.
    final RoomConditionRecord? record =
        fetched == null || fetched.status == RoomConditionStatus.draft
        ? null
        : fetched;
    final List<RoomConditionItem> items = record == null
        ? const <RoomConditionItem>[]
        : await conditionRepo.getItemsForRecord(record.id);
    return _TenantRoomConditionData(
      group: group,
      viewer: viewer,
      record: record,
      items: items,
    );
  }

  void _reload() {
    setState(() {
      _future = _load();
    });
  }

  Future<void> _acknowledge(_TenantRoomConditionData data) async {
    final RoomConditionRecord? record = data.record;
    if (record == null || _busy) return;
    final String note = _noteController.text.trim();
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Acknowledge room condition?',
          style: AppTypography.h2.copyWith(fontSize: 18),
        ),
        content: SingleChildScrollView(
          child: Text(
            'You confirm that you reviewed the initial room condition record for ${record.roomLabel} '
            '(${record.itemCount} item${record.itemCount == 1 ? '' : 's'}).'
            '${note.isEmpty ? '' : '\n\nYour note: “$note”'}'
            '\n\nAcknowledged confirms review only; it does not establish responsibility for future damage or loss. Once acknowledged, the record is locked.',
            style: AppTypography.body.copyWith(
              color: AppColors.textSecondary,
              height: 1.45,
            ),
          ),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            style: TextButton.styleFrom(foregroundColor: AppColors.olive),
            child: const Text(
              'Cancel',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.forestDeep),
            child: const Text(
              'Acknowledge',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      final String? profileId = context.read<AppSession>().profile?.id;
      if (profileId == null) {
        throw const RepositoryException('Sign in again to acknowledge.');
      }
      await context.read<RoomConditionRepository>().acknowledgeRecord(
        recordId: record.id,
        tenantProfileId: profileId,
        note: note,
      );
      if (!mounted) return;
      _noteController.clear();
      _reload();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Room condition acknowledged.')),
        );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              error is RepositoryException ? error.message : 'Could not acknowledge the room condition. Please try again.',
            ),
          ),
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
        title: const Text('Room condition'),
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.pop(),
        ),
      ),
      body: FutureBuilder<_TenantRoomConditionData>(
        future: _future,
        builder:
            (
              BuildContext context,
              AsyncSnapshot<_TenantRoomConditionData> snapshot,
            ) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError || !snapshot.hasData) {
                return EmptyState(
                  icon: Icons.fact_check_outlined,
                  title: 'Room condition not available',
                  message:
                      snapshot.error?.toString() ??
                      'This room condition record is no longer available.',
                  action: AppButton(
                    label: 'Back',
                    variant: AppButtonVariant.secondary,
                    onPressed: () => context.pop(),
                  ),
                );
              }
              final _TenantRoomConditionData data = snapshot.data!;
              final OccupancyGroup? group = data.group;
              final RoomConditionRecord? record = data.record;
              if (group == null) {
                return EmptyState(
                  icon: Icons.fact_check_outlined,
                  title: 'No active occupancy group',
                  message: 'Room condition records are available once your occupancy group is active.',
                  action: AppButton(
                    label: 'Back',
                    variant: AppButtonVariant.secondary,
                    onPressed: () => context.pop(),
                  ),
                );
              }
              if (record == null) {
                return EmptyState(
                  icon: Icons.fact_check_outlined,
                  title: 'No room condition published yet',
                  message:
                      'Your Owner has not yet published the initial room condition record for ${group.roomLabel}. It will appear here once published.',
                  action: AppButton(
                    label: 'Back',
                    variant: AppButtonVariant.secondary,
                    onPressed: () => context.pop(),
                  ),
                );
              }
              final bool awaiting =
                  record.status == RoomConditionStatus.awaitingAcknowledgment;
              final bool isDesignated =
                  data.viewer?.membershipType == MemberType.designated &&
                  data.viewer?.isActive == true;
              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(group.groupName, style: AppTypography.display),
                    const SizedBox(height: 4),
                    Text(
                      '${group.roomLabel} · Initial room condition',
                      style: AppTypography.bodyLarge.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    StatusPill(
                      label: record.status.label,
                      tone: conditionTone(record.status),
                    ),
                    const SizedBox(height: 14),
                    AppCard(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: <Widget>[
                          _MetaRow(
                            icon: Icons.format_list_numbered_rounded,
                            label: 'Items recorded',
                            value:
                                '${record.itemCount} item${record.itemCount == 1 ? '' : 's'}',
                          ),
                          if (record.publishedAt != null) ...<Widget>[
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 10),
                              child: Divider(height: 1),
                            ),
                            _MetaRow(
                              icon: Icons.publish_rounded,
                              label: 'Published',
                              value: AppFormat.dateTime(record.publishedAt!),
                            ),
                          ],
                          if (record.acknowledgedAt != null) ...<Widget>[
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 10),
                              child: Divider(height: 1),
                            ),
                            _MetaRow(
                              icon: Icons.verified_outlined,
                              label: 'Acknowledged',
                              value: AppFormat.dateTime(record.acknowledgedAt!),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (record.generalNotes != null &&
                        record.generalNotes!.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 12),
                      AppCard(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            const Text(
                              'OWNER’S GENERAL NOTES',
                              style: TextStyle(
                                fontFamily: AppTypography.family,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.0,
                                color: AppColors.olive,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              record.generalNotes!,
                              style: AppTypography.body.copyWith(height: 1.45),
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (record.status ==
                        RoomConditionStatus.acknowledged) ...<Widget>[
                      const SizedBox(height: 12),
                      const _InfoBanner(
                        icon: Icons.verified_rounded,
                        color: AppColors.successBg,
                        iconColor: AppColors.successText,
                        text: 'Acknowledged by the Designated Tenant. This record is now locked and read-only.',
                      ),
                    ] else if (record.status ==
                        RoomConditionStatus.unacknowledgedClosed) ...<Widget>[
                      const SizedBox(height: 12),
                      const _InfoBanner(
                        icon: Icons.info_outline_rounded,
                        color: AppColors.surfaceVariant,
                        iconColor: AppColors.textSecondary,
                        text: 'The occupancy group closed before this record was acknowledged. It is kept as read-only history.',
                      ),
                    ] else if (awaiting && !isDesignated) ...<Widget>[
                      const SizedBox(height: 12),
                      const _InfoBanner(
                        icon: Icons.hourglass_empty_rounded,
                        color: AppColors.warningBg,
                        iconColor: AppColors.warningText,
                        text: 'Waiting for the Designated Tenant to acknowledge this record. Only the Designated Tenant can acknowledge; all active members can view it.',
                      ),
                    ],
                    if (record.tenantNote != null &&
                        record.tenantNote!.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 12),
                      AppCard(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            const Text(
                              'DESIGNATED TENANT’S ACKNOWLEDGMENT NOTE',
                              style: TextStyle(
                                fontFamily: AppTypography.family,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.0,
                                color: AppColors.olive,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              record.tenantNote!,
                              style: AppTypography.body.copyWith(height: 1.45),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SectionHeader(title: 'Room items and condition'),
                    if (data.items.isEmpty)
                      AppCard(
                        padding: const EdgeInsets.all(14),
                        child: Text(
                          'No items were listed in this record.',
                          style: AppTypography.bodySmall,
                        ),
                      )
                    else
                      for (final RoomConditionItem item
                          in data.items) ...<Widget>[
                        AppCard(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Expanded(
                                    child: Text(
                                      item.itemName,
                                      style: AppTypography.title.copyWith(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  _ConditionPill(condition: item.condition),
                                ],
                              ),
                              if (item.notes != null &&
                                  item.notes!.isNotEmpty) ...<Widget>[
                                const SizedBox(height: 6),
                                Text(
                                  item.notes!,
                                  style: AppTypography.bodySmall.copyWith(
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                    if (awaiting && isDesignated) ...<Widget>[
                      const SizedBox(height: 8),
                      AppCard(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'Acknowledge this record',
                              style: AppTypography.title.copyWith(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Acknowledged confirms review only; it does not establish responsibility for future damage or loss. Once acknowledged, the record is locked; new issues should be reported as incidents.',
                              style: AppTypography.bodySmall.copyWith(
                                height: 1.45,
                              ),
                            ),
                            const SizedBox(height: 14),
                            AppTextField(
                              label: 'Acknowledgment note (optional)',
                              hint: 'e.g. All items match what we saw at move-in.',
                              controller: _noteController,
                              maxLines: 2,
                              maxLength: 300,
                              enabled: !_busy,
                            ),
                            const SizedBox(height: 14),
                            AppButton(
                              label: 'Acknowledge room condition',
                              icon: Icons.verified_outlined,
                              expand: true,
                              isLoading: _busy,
                              onPressed: _busy
                                  ? null
                                  : () => _acknowledge(data),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              );
            },
      ),
    );
  }
}

class _MetaRow extends StatelessWidget {
  const _MetaRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Icon(icon, size: 18, color: AppColors.olive),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                label.toUpperCase(),
                style: const TextStyle(
                  fontFamily: AppTypography.family,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.0,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  fontFamily: AppTypography.family,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ],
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

class _ConditionPill extends StatelessWidget {
  const _ConditionPill({required this.condition});

  final RoomItemCondition condition;

  @override
  Widget build(BuildContext context) {
    final StatusTone tone = switch (condition) {
      RoomItemCondition.good => StatusTone.success,
      RoomItemCondition.fair => StatusTone.warning,
      RoomItemCondition.damaged => StatusTone.danger,
      RoomItemCondition.missing => StatusTone.missing,
    };
    return StatusPill(label: condition.label, tone: tone);
  }
}
