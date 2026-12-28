import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app/state/app_session.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_tab_header.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/notification_bell.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../data/models/property.dart';
import '../../../data/models/room.dart';
import '../../../data/repositories/property_repository.dart';

class OwnerPropertiesTab extends StatefulWidget {
  const OwnerPropertiesTab({
    super.key,
    required this.unreadCount,
    required this.onBell,
  });

  final int unreadCount;
  final VoidCallback onBell;

  @override
  State<OwnerPropertiesTab> createState() => _OwnerPropertiesTabState();
}

class _PropertyWithRooms {
  const _PropertyWithRooms(this.property, this.rooms);

  final Property property;
  final List<Room> rooms;
}

class _OwnerPropertiesData {
  const _OwnerPropertiesData({required this.active, required this.archived});

  final List<_PropertyWithRooms> active;
  final List<_PropertyWithRooms> archived;
}

class _OwnerPropertiesTabState extends State<OwnerPropertiesTab> {
  late Future<_OwnerPropertiesData> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_OwnerPropertiesData> _load() async {
    final PropertyRepository repo = context.read<PropertyRepository>();
    final profile = context.read<AppSession>().profile;
    if (profile == null) {
      return const _OwnerPropertiesData(
        active: <_PropertyWithRooms>[],
        archived: <_PropertyWithRooms>[],
      );
    }
    final List<Property> props = await repo.getProperties(
      profile.id,
      includeArchived: true,
    );
    final List<_PropertyWithRooms> active = <_PropertyWithRooms>[];
    final List<_PropertyWithRooms> archived = <_PropertyWithRooms>[];
    for (final Property property in props) {
      final List<Room> rooms = await repo.getRooms(property.id);
      final _PropertyWithRooms item = _PropertyWithRooms(property, rooms);
      if (property.isActive) {
        active.add(item);
      } else {
        archived.add(item);
      }
    }
    return _OwnerPropertiesData(active: active, archived: archived);
  }

  void _reload() {
    setState(() {
      _future = _load();
    });
  }

  Future<void> _addProperty() async {
    await context.push('/owner/properties/new');
    if (mounted) _reload();
  }

  Future<void> _openProperty(Property property) async {
    await context.push('/owner/properties/${property.id}');
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Column(
        children: <Widget>[
          AppTabHeader(
            title: 'Properties',
            subtitle: 'Active properties and room availability',
            trailing: NotificationBell(
              unreadCount: widget.unreadCount,
              onTap: widget.onBell,
            ),
          ),
          Expanded(
            child: FutureBuilder<_OwnerPropertiesData>(
              future: _future,
              builder:
                  (
                    BuildContext context,
                    AsyncSnapshot<_OwnerPropertiesData> snapshot,
                  ) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final _OwnerPropertiesData data =
                        snapshot.data ??
                        const _OwnerPropertiesData(
                          active: <_PropertyWithRooms>[],
                          archived: <_PropertyWithRooms>[],
                        );
                    if (data.active.isEmpty && data.archived.isEmpty) {
                      return EmptyState(
                        icon: Icons.apartment_rounded,
                        title: 'No properties yet',
                        message: 'Create your first property to start adding rooms and tenants.',
                        action: AppButton(
                          label: 'Add property',
                          icon: Icons.add_home_outlined,
                          onPressed: _addProperty,
                        ),
                      );
                    }
                    return ListView(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                      children: <Widget>[
                        for (final _PropertyWithRooms item
                            in data.active) ...<Widget>[
                          _PropertyCard(
                            item: item,
                            onTap: () => _openProperty(item.property),
                          ),
                          const SizedBox(height: 12),
                        ],
                        const SizedBox(height: 4),
                        AppButton(
                          label: 'Add property',
                          icon: Icons.add_home_outlined,
                          variant: AppButtonVariant.secondary,
                          expand: true,
                          onPressed: _addProperty,
                        ),
                        if (data.archived.isNotEmpty) ...<Widget>[
                          const SectionHeader(title: 'Archived properties'),
                          for (final _PropertyWithRooms item
                              in data.archived) ...<Widget>[
                            _PropertyCard(
                              item: item,
                              onTap: () => _openProperty(item.property),
                            ),
                            const SizedBox(height: 12),
                          ],
                        ],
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

class _PropertyCard extends StatelessWidget {
  const _PropertyCard({required this.item, required this.onTap});

  final _PropertyWithRooms item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Property property = item.property;
    return AppCard(
      padding: const EdgeInsets.all(16),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.limeCream,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.apartment_rounded,
                  color: AppColors.olive,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      property.name,
                      style: AppTypography.title.copyWith(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(property.address, style: AppTypography.bodySmall),
                  ],
                ),
              ),
              if (!property.isActive) ...<Widget>[
                const SizedBox(width: 8),
                const StatusPill(label: 'Archived', tone: StatusTone.neutral),
              ],
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.textSecondary,
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (!property.isActive)
            Text(
              'Read-only — restore the property to manage its rooms.',
              style: AppTypography.bodySmall,
            )
          else if (item.rooms.isEmpty)
            Text(
              'No rooms yet — add a room to get started.',
              style: AppTypography.bodySmall,
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: item.rooms
                  .map((Room room) => _RoomChip(room: room))
                  .toList(),
            ),
        ],
      ),
    );
  }
}

class _RoomChip extends StatelessWidget {
  const _RoomChip({required this.room});

  final Room room;

  Color get _dotColor => switch (room.availability) {
    RoomAvailability.occupied => AppColors.olive,
    RoomAvailability.reserved => const Color(0xFFB77900),
    RoomAvailability.vacant => AppColors.disabledText,
  };

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.surfaceVariant,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: _dotColor, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            '${room.label} · ${room.availability.label}',
            style: const TextStyle(
              fontFamily: AppTypography.family,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
