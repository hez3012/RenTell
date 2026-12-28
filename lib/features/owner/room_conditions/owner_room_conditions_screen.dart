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
import '../../../core/widgets/status_pill.dart';
import '../../../data/models/room_condition.dart';
import '../../../data/repositories/room_condition_repository.dart';

class OwnerRoomConditionsScreen extends StatefulWidget {
  const OwnerRoomConditionsScreen({super.key});

  @override
  State<OwnerRoomConditionsScreen> createState() =>
      _OwnerRoomConditionsScreenState();
}

class _OwnerRoomConditionsScreenState extends State<OwnerRoomConditionsScreen> {
  late Future<List<RoomConditionRecord>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<RoomConditionRecord>> _load() async {
    final String? ownerId = context.read<AppSession>().profile?.id;
    if (ownerId == null) return const <RoomConditionRecord>[];
    return context.read<RoomConditionRepository>().getRecordsForOwner(ownerId);
  }

  void _reload() {
    setState(() {
      _future = _load();
    });
  }

  Future<void> _create() async {
    final bool? changed = await context.push<bool>(
      '/owner/room-conditions/new',
    );
    if (changed == true && mounted) _reload();
  }

  Future<void> _open(RoomConditionRecord record) async {
    await context.push('/owner/room-conditions/${record.id}');
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Room conditions'),
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.pop(),
        ),
      ),
      body: FutureBuilder<List<RoomConditionRecord>>(
        future: _future,
        builder:
            (
              BuildContext context,
              AsyncSnapshot<List<RoomConditionRecord>> snapshot,
            ) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              final List<RoomConditionRecord> records =
                  snapshot.data ?? const <RoomConditionRecord>[];
              return ListView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
                children: <Widget>[
                  AppButton(
                    label: 'New condition record',
                    icon: Icons.add_rounded,
                    expand: true,
                    onPressed: _create,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Initial room-condition records are shared with the active group. The Designated Tenant acknowledges the record after it is published.',
                    style: AppTypography.bodySmall.copyWith(height: 1.45),
                  ),
                  const SizedBox(height: 16),
                  if (records.isEmpty)
                    EmptyState(
                      icon: Icons.fact_check_outlined,
                      title: 'No condition records yet',
                      message: 'Create an initial room-condition record for a setup or active occupancy group, then publish it for tenant acknowledgment.',
                      action: AppButton(
                        label: 'New condition record',
                        icon: Icons.add_rounded,
                        onPressed: _create,
                      ),
                    )
                  else
                    for (final RoomConditionRecord record
                        in records) ...<Widget>[
                      _RecordCard(record: record, onTap: () => _open(record)),
                      const SizedBox(height: 10),
                    ],
                ],
              );
            },
      ),
    );
  }
}

class _RecordCard extends StatelessWidget {
  const _RecordCard({required this.record, required this.onTap});

  final RoomConditionRecord record;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    String detail =
        '${record.itemCount} item${record.itemCount == 1 ? '' : 's'}';
    if (record.acknowledgedAt != null) {
      detail += ' · Acknowledged ${AppFormat.date(record.acknowledgedAt!)}';
    } else if (record.publishedAt != null) {
      detail += ' · Published ${AppFormat.date(record.publishedAt!)}';
    }
    return AppCard(
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Row(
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
              Icons.fact_check_outlined,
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
                  record.groupName,
                  style: AppTypography.title.copyWith(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(record.roomLabel, style: AppTypography.bodySmall),
                const SizedBox(height: 2),
                Text(
                  detail,
                  style: AppTypography.bodySmall.copyWith(fontSize: 11.5),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          StatusPill(
            label: record.status.label,
            tone: conditionTone(record.status),
          ),
          const Icon(
            Icons.chevron_right_rounded,
            color: AppColors.textSecondary,
            size: 20,
          ),
        ],
      ),
    );
  }
}
