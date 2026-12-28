import 'package:flutter/material.dart';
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
import '../../../core/widgets/status_pill.dart';
import '../../../data/models/occupancy_group.dart';
import '../../../data/models/property.dart';
import '../../../data/models/room.dart';
import '../../../data/repositories/occupancy_repository.dart';
import '../../../data/repositories/property_repository.dart';
import '../../../data/repositories/repository_exception.dart';

class RoomDetailScreen extends StatefulWidget {
  const RoomDetailScreen({super.key, required this.roomId});

  final String roomId;

  @override
  State<RoomDetailScreen> createState() => _RoomDetailScreenState();
}

class _RoomDetailData {
  const _RoomDetailData({
    required this.room,
    required this.property,
    required this.group,
  });

  final Room room;
  final Property? property;
  final OccupancyGroup? group;
}

StatusTone _groupTone(OccupancyStatus status) => switch (status) {
  OccupancyStatus.setup => StatusTone.warning,
  OccupancyStatus.active => StatusTone.success,
  OccupancyStatus.closed => StatusTone.neutral,
  OccupancyStatus.cancelled => StatusTone.danger,
};

class _RoomDetailScreenState extends State<RoomDetailScreen> {
  late Future<_RoomDetailData> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_RoomDetailData> _load() async {
    final PropertyRepository propertyRepo = context.read<PropertyRepository>();
    final OccupancyRepository occupancyRepo = context
        .read<OccupancyRepository>();
    final Room? room = await propertyRepo.getRoom(widget.roomId);
    if (room == null) {
      throw const RepositoryException('Room not found.');
    }
    final Property? property = await propertyRepo.getProperty(room.propertyId);
    final OccupancyGroup? group = await occupancyRepo.getGroupForRoom(
      widget.roomId,
    );
    return _RoomDetailData(room: room, property: property, group: group);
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

  Future<void> _openGroup(OccupancyGroup group) async {
    await context.push('/owner/groups/${group.id}');
    if (mounted) _reload();
  }

  Future<void> _createGroup() async {
    await context.push('/owner/rooms/${widget.roomId}/setup-group');
    if (mounted) _reload();
  }

  Future<void> _editRoom() async {
    await context.push('/owner/rooms/${widget.roomId}/edit');
    if (mounted) _reload();
  }

  Future<void> _archiveRoom() async {
    final bool confirmed = await showAppConfirmDialog(
      context,
      title: 'Archive room?',
      message: 'Archiving hides this room from room pickers and makes it read-only. It is only allowed while the room is vacant (no active or setup occupancy group).',
      confirmLabel: 'Archive',
    );
    if (!confirmed || !mounted) return;
    try {
      await context.read<PropertyRepository>().archiveRoom(widget.roomId);
      if (!mounted) return;
      _reload();
      _snack('Room archived.');
    } catch (error) {
      if (!mounted) return;
      _snack(
        error is RepositoryException
            ? error.message
            : 'Could not archive the room.',
      );
    }
  }

  Future<void> _restoreRoom() async {
    try {
      await context.read<PropertyRepository>().restoreRoom(widget.roomId);
      if (!mounted) return;
      _reload();
      _snack('Room restored.');
    } catch (error) {
      if (!mounted) return;
      _snack(
        error is RepositoryException
            ? error.message
            : 'Could not restore the room.',
      );
    }
  }

  Future<void> _deleteRoom() async {
    final bool confirmed = await showAppConfirmDialog(
      context,
      title: 'Delete room?',
      message: 'Only a room with zero occupancy history can be deleted. This cannot be undone.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    try {
      await context.read<PropertyRepository>().deleteEmptyRoom(widget.roomId);
      if (!mounted) return;
      context.pop(true);
    } catch (error) {
      if (!mounted) return;
      _snack(
        error is RepositoryException
            ? error.message
            : 'Could not delete the room.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Room'),
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.pop(),
        ),
      ),
      body: FutureBuilder<_RoomDetailData>(
        future: _future,
        builder: (BuildContext context, AsyncSnapshot<_RoomDetailData> snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return EmptyState(
              icon: Icons.meeting_room_outlined,
              title: 'Room not available',
              message:
                  snapshot.error?.toString() ?? 'This room no longer exists.',
              action: AppButton(label: 'Back', onPressed: () => context.pop()),
            );
          }
          final _RoomDetailData data = snapshot.data!;
          final Room room = data.room;
          final Property? property = data.property;
          final OccupancyGroup? group = data.group;
          final bool propertyActive = property?.isActive ?? false;
          final bool canEdit = !room.archived && propertyActive;
          final bool canArchive =
              !room.archived && propertyActive && group == null;
          final bool canRestore = room.archived && propertyActive;
          final bool canDelete = canEdit && group == null;

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  property?.name.toUpperCase() ?? 'ROOM',
                  style: const TextStyle(
                    fontFamily: AppTypography.family,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                    color: AppColors.olive,
                  ),
                ),
                const SizedBox(height: 6),
                Text(room.label, style: AppTypography.display),
                if (room.description != null &&
                    room.description!.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 8),
                  Text(
                    room.description!,
                    style: AppTypography.bodyLarge.copyWith(
                      color: AppColors.textSecondary,
                      height: 1.45,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    if (!room.archived)
                      StatusPill(
                        label: room.availability.label,
                        tone: roomAvailabilityTone(room.availability),
                      ),
                    if (room.archived)
                      const StatusPill(
                        label: 'Archived',
                        tone: StatusTone.neutral,
                      ),
                    if (property != null && !propertyActive)
                      const StatusPill(
                        label: 'Property archived',
                        tone: StatusTone.warning,
                      ),
                  ],
                ),
                if (room.archived) ...<Widget>[
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.warningBg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'Archived — hidden from room pickers. Restore the room to manage it again.',
                      style: TextStyle(
                        fontFamily: AppTypography.family,
                        fontSize: 12.5,
                        height: 1.4,
                        fontWeight: FontWeight.w600,
                        color: AppColors.warningText,
                      ),
                    ),
                  ),
                ] else if (!propertyActive) ...<Widget>[
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.warningBg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'The property is archived and read-only. Restore the property first.',
                      style: TextStyle(
                        fontFamily: AppTypography.family,
                        fontSize: 12.5,
                        height: 1.4,
                        fontWeight: FontWeight.w600,
                        color: AppColors.warningText,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                if (group != null) ...<Widget>[
                  AppCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: AppColors.limeCream,
                                borderRadius: BorderRadius.circular(13),
                              ),
                              child: const Icon(
                                Icons.groups_outlined,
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
                                    group.groupName,
                                    style: AppTypography.title.copyWith(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    group.status.label,
                                    style: AppTypography.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            StatusPill(
                              label: group.status.label,
                              tone: _groupTone(group.status),
                            ),
                          ],
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 14),
                          child: Divider(height: 1),
                        ),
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
                                      size: 17,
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
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  AppButton(
                    label: 'Open occupancy group',
                    icon: Icons.arrow_forward_rounded,
                    expand: true,
                    onPressed: () => _openGroup(group),
                  ),
                ] else if (!room.archived && propertyActive) ...<Widget>[
                  AppButton(
                    label: 'Create occupancy group',
                    icon: Icons.add_rounded,
                    expand: true,
                    onPressed: _createGroup,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'A new group starts in Setup / Pre-activation and reserves this room.',
                    style: AppTypography.bodySmall,
                  ),
                ],
                const SizedBox(height: 18),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: AppButton(
                        label: 'Edit room',
                        icon: Icons.edit_outlined,
                        variant: AppButtonVariant.secondary,
                        onPressed: canEdit ? _editRoom : null,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: AppButton(
                        label: room.archived ? 'Restore' : 'Archive',
                        icon: room.archived
                            ? Icons.restore_rounded
                            : Icons.archive_outlined,
                        variant: AppButtonVariant.secondary,
                        onPressed: canArchive
                            ? _archiveRoom
                            : (canRestore ? _restoreRoom : null),
                      ),
                    ),
                  ],
                ),
                if (canDelete) ...<Widget>[
                  const SizedBox(height: 8),
                  Center(
                    child: TextButton.icon(
                      onPressed: _deleteRoom,
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.dangerText,
                      ),
                      icon: const Icon(Icons.delete_outline_rounded, size: 18),
                      label: const Text(
                        'Delete room',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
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
