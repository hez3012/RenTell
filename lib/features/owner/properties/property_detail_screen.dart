import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/status_mappers.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../data/models/occupancy_group.dart';
import '../../../data/models/property.dart';
import '../../../data/models/room.dart';
import '../../../data/repositories/occupancy_repository.dart';
import '../../../data/repositories/property_repository.dart';
import '../../../data/repositories/repository_exception.dart';

class PropertyDetailScreen extends StatefulWidget {
  const PropertyDetailScreen({super.key, required this.propertyId});

  final String propertyId;

  @override
  State<PropertyDetailScreen> createState() => _PropertyDetailScreenState();
}

class _PropertyDetailData {
  const _PropertyDetailData({
    required this.property,
    required this.activeRooms,
    required this.archivedRooms,
    required this.roomGroups,
  });

  final Property property;
  final List<Room> activeRooms;
  final List<Room> archivedRooms;
  final Map<String, OccupancyGroup?> roomGroups;
}

class _PropertyDetailScreenState extends State<PropertyDetailScreen> {
  late Future<_PropertyDetailData> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_PropertyDetailData> _load() async {
    final PropertyRepository propertyRepo = context.read<PropertyRepository>();
    final OccupancyRepository occupancyRepo = context
        .read<OccupancyRepository>();
    final Property? property = await propertyRepo.getProperty(
      widget.propertyId,
    );
    if (property == null) {
      throw const RepositoryException('Property not found.');
    }
    final List<Room> allRooms = await propertyRepo.getRooms(
      widget.propertyId,
      includeArchived: true,
    );
    final List<Room> activeRooms = allRooms
        .where((Room r) => !r.archived)
        .toList();
    final List<Room> archivedRooms = allRooms
        .where((Room r) => r.archived)
        .toList();
    final Map<String, OccupancyGroup?> roomGroups = <String, OccupancyGroup?>{};
    for (final Room room in activeRooms) {
      roomGroups[room.id] = await occupancyRepo.getGroupForRoom(room.id);
    }
    return _PropertyDetailData(
      property: property,
      activeRooms: activeRooms,
      archivedRooms: archivedRooms,
      roomGroups: roomGroups,
    );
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

  Future<void> _openRoom(Room room) async {
    await context.push('/owner/rooms/${room.id}');
    if (mounted) _reload();
  }

  Future<void> _edit() async {
    await context.push('/owner/properties/${widget.propertyId}/edit');
    if (mounted) _reload();
  }

  Future<void> _addRoom() async {
    await context.push('/owner/properties/${widget.propertyId}/rooms/new');
    if (mounted) _reload();
  }

  Future<void> _archive() async {
    final bool confirmed = await showAppConfirmDialog(
      context,
      title: 'Archive property?',
      message: 'Archiving hides this property from active lists and makes it read-only. It is only allowed when all rooms have no active or setup occupancy groups.',
      confirmLabel: 'Archive',
    );
    if (!confirmed || !mounted) return;
    try {
      await context.read<PropertyRepository>().archiveProperty(
        widget.propertyId,
      );
      if (!mounted) return;
      _reload();
      _snack('Property archived.');
    } catch (error) {
      if (!mounted) return;
      _snack(
        error is RepositoryException
            ? error.message
            : 'Could not archive the property.',
      );
    }
  }

  Future<void> _restore() async {
    try {
      await context.read<PropertyRepository>().restoreProperty(
        widget.propertyId,
      );
      if (!mounted) return;
      _reload();
      _snack('Property restored.');
    } catch (error) {
      if (!mounted) return;
      _snack('Could not restore the property.');
    }
  }

  Future<void> _deleteEmptyProperty() async {
    final bool confirmed = await showAppConfirmDialog(
      context,
      title: 'Delete empty property?',
      message: 'This permanently deletes this property because it has zero rooms and no occupancy history. This cannot be undone.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    try {
      await context.read<PropertyRepository>().deleteEmptyProperty(
        widget.propertyId,
      );
      if (!mounted) return;
      context.pop(true);
    } catch (error) {
      if (!mounted) return;
      _snack(
        error is RepositoryException
            ? error.message
            : 'Could not delete the property.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Property'),
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.pop(),
        ),
      ),
      body: FutureBuilder<_PropertyDetailData>(
        future: _future,
        builder:
            (
              BuildContext context,
              AsyncSnapshot<_PropertyDetailData> snapshot,
            ) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError || !snapshot.hasData) {
                return EmptyState(
                  icon: Icons.apartment_outlined,
                  title: 'Property not available',
                  message:
                      snapshot.error?.toString() ??
                      'This property no longer exists.',
                  action: AppButton(
                    label: 'Back to properties',
                    onPressed: () => context.pop(),
                  ),
                );
              }
              final _PropertyDetailData data = snapshot.data!;
              final Property property = data.property;
              final bool active = property.isActive;
              final bool isEmpty =
                  data.activeRooms.isEmpty && data.archivedRooms.isEmpty;

              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(property.name, style: AppTypography.display),
                    const SizedBox(height: 8),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Padding(
                          padding: EdgeInsets.only(top: 2),
                          child: Icon(
                            Icons.location_on_outlined,
                            size: 17,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            property.address,
                            style: AppTypography.body.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (property.description != null &&
                        property.description!.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 10),
                      Text(
                        property.description!,
                        style: AppTypography.bodyLarge.copyWith(height: 1.45),
                      ),
                    ],
                    if (!active) ...<Widget>[
                      const SizedBox(height: 14),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.warningBg,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Text(
                          'Archived — read-only. Restore the property to manage its rooms.',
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
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: AppButton(
                            label: 'Edit',
                            icon: Icons.edit_outlined,
                            variant: AppButtonVariant.secondary,
                            onPressed: active ? _edit : null,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: AppButton(
                            label: active ? 'Archive' : 'Restore',
                            icon: active
                                ? Icons.archive_outlined
                                : Icons.restore_rounded,
                            variant: active
                                ? AppButtonVariant.secondary
                                : AppButtonVariant.primary,
                            onPressed: active ? _archive : _restore,
                          ),
                        ),
                      ],
                    ),
                    if (isEmpty) ...<Widget>[
                      const SizedBox(height: 10),
                      Center(
                        child: TextButton.icon(
                          onPressed: _deleteEmptyProperty,
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.dangerText,
                          ),
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            size: 18,
                          ),
                          label: const Text(
                            'Delete empty property',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ],
                    SectionHeader(title: 'Rooms (${data.activeRooms.length})'),
                    if (data.activeRooms.isEmpty)
                      AppCard(
                        padding: const EdgeInsets.all(14),
                        child: Text(
                          'No rooms yet. Add a room to start accepting tenants.',
                          style: AppTypography.bodySmall,
                        ),
                      )
                    else
                      for (final Room room in data.activeRooms) ...<Widget>[
                        _PropertyRoomCard(
                          room: room,
                          group: data.roomGroups[room.id],
                          onTap: () => _openRoom(room),
                        ),
                        const SizedBox(height: 10),
                      ],
                    if (active) ...<Widget>[
                      const SizedBox(height: 6),
                      AppButton(
                        label: 'Add room',
                        icon: Icons.add_rounded,
                        variant: AppButtonVariant.secondary,
                        expand: true,
                        onPressed: _addRoom,
                      ),
                    ],
                    if (data.archivedRooms.isNotEmpty) ...<Widget>[
                      SectionHeader(
                        title: 'Archived rooms (${data.archivedRooms.length})',
                        topPadding: 24,
                      ),
                      for (final Room room in data.archivedRooms) ...<Widget>[
                        _PropertyRoomCard(
                          room: room,
                          group: null,
                          onTap: () => _openRoom(room),
                        ),
                        const SizedBox(height: 10),
                      ],
                    ],
                  ],
                ),
              );
            },
      ),
    );
  }
}

class _PropertyRoomCard extends StatelessWidget {
  const _PropertyRoomCard({
    required this.room,
    required this.group,
    required this.onTap,
  });

  final Room room;
  final OccupancyGroup? group;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Row(
        children: <Widget>[
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.limeCream,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.meeting_room_outlined,
              size: 20,
              color: AppColors.forestDeep,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  room.label,
                  style: AppTypography.title.copyWith(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (room.description != null &&
                    room.description!.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 2),
                  Text(
                    room.description!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodySmall,
                  ),
                ],
                if (group != null) ...<Widget>[
                  const SizedBox(height: 4),
                  Text(
                    group!.groupName,
                    style: const TextStyle(
                      fontFamily: AppTypography.family,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.olive,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          StatusPill(
            label: room.archived ? 'Archived' : room.availability.label,
            tone: room.archived
                ? StatusTone.neutral
                : roomAvailabilityTone(room.availability),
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
