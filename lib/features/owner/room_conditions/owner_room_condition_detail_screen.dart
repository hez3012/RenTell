import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/status_mappers.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../data/models/room_condition.dart';
import '../../../data/repositories/room_condition_repository.dart';

class OwnerRoomConditionDetailScreen extends StatefulWidget {
  const OwnerRoomConditionDetailScreen({super.key, required this.recordId});

  final String recordId;

  @override
  State<OwnerRoomConditionDetailScreen> createState() =>
      _OwnerRoomConditionDetailScreenState();
}

class _RecordDetailData {
  const _RecordDetailData({required this.record, required this.items});

  final RoomConditionRecord record;
  final List<RoomConditionItem> items;
}

class _OwnerRoomConditionDetailScreenState
    extends State<OwnerRoomConditionDetailScreen> {
  late Future<_RecordDetailData> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_RecordDetailData> _load() async {
    final RoomConditionRepository repo = context
        .read<RoomConditionRepository>();
    final RoomConditionRecord? record = await repo.getRecordById(
      widget.recordId,
    );
    if (record == null) {
      throw StateError('Room condition record not found.');
    }
    final List<RoomConditionItem> items = await repo.getItemsForRecord(
      record.id,
    );
    return _RecordDetailData(record: record, items: items);
  }

  void _reload() {
    setState(() {
      _future = _load();
    });
  }

  Future<void> _edit() async {
    final bool? changed = await context.push<bool>(
      '/owner/room-conditions/${widget.recordId}/edit',
    );
    if (changed == true && mounted) _reload();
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
      body: FutureBuilder<_RecordDetailData>(
        future: _future,
        builder: (BuildContext context, AsyncSnapshot<_RecordDetailData> snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return EmptyState(
              icon: Icons.fact_check_outlined,
              title: 'Record not available',
              message: 'This room condition record no longer exists.',
              action: AppButton(label: 'Back', onPressed: () => context.pop()),
            );
          }
          final _RecordDetailData data = snapshot.data!;
          final RoomConditionRecord record = data.record;
          final bool editable =
              record.status == RoomConditionStatus.draft ||
              record.status == RoomConditionStatus.awaitingAcknowledgment;
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(record.groupName, style: AppTypography.display),
                const SizedBox(height: 4),
                Text(
                  record.roomLabel,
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
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      _MetaRow(
                        icon: Icons.format_list_numbered_rounded,
                        label: 'Items',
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
                          label: 'Acknowledged by Designated Tenant',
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
                          'GENERAL NOTES',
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
                if (record.tenantNote != null &&
                    record.tenantNote!.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 12),
                  AppCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Text(
                          'TENANT ACKNOWLEDGMENT NOTE',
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
                if (editable) ...<Widget>[
                  const SizedBox(height: 16),
                  AppButton(
                    label: record.status == RoomConditionStatus.draft
                        ? 'Edit draft / publish'
                        : 'Edit items',
                    icon: Icons.edit_outlined,
                    expand: true,
                    onPressed: _edit,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    record.status == RoomConditionStatus.draft
                        ? 'Drafts are visible to the Owner only. Publishing requires at least one item.'
                        : 'Waiting for the Designated Tenant to acknowledge. You may still edit this record until it is acknowledged.',
                    style: AppTypography.bodySmall.copyWith(height: 1.45),
                  ),
                ] else ...<Widget>[
                  const SizedBox(height: 10),
                  Text(
                    record.status == RoomConditionStatus.acknowledged
                        ? 'Acknowledged records are locked and immutable. New issues should be filed as incident reports.'
                        : 'This record is read-only.',
                    style: AppTypography.bodySmall.copyWith(height: 1.45),
                  ),
                ],
                SectionHeader(title: 'Items (${data.items.length})'),
                if (data.items.isEmpty)
                  AppCard(
                    padding: const EdgeInsets.all(14),
                    child: Text(
                      'No items in this record yet.',
                      style: AppTypography.bodySmall,
                    ),
                  )
                else
                  for (final RoomConditionItem item in data.items) ...<Widget>[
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
