import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/state/app_session.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_tab_header.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/notification_bell.dart';
import '../../../data/models/property.dart';
import '../../../data/models/room.dart';
import '../../../data/repositories/property_repository.dart';

class OwnerPropertiesTab extends StatefulWidget {
  const OwnerPropertiesTab({
    super.key,
    required this.unreadCount,
    required this.onBell,
    required this.onSoon,
  });

  final int unreadCount;
  final VoidCallback onBell;
  final void Function(String label) onSoon;

  @override
  State<OwnerPropertiesTab> createState() => _OwnerPropertiesTabState();
}

class _PropertyWithRooms {
  const _PropertyWithRooms(this.property, this.rooms);

  final Property property;
  final List<Room> rooms;
}

class _OwnerPropertiesTabState extends State<OwnerPropertiesTab> {
  late final Future<List<_PropertyWithRooms>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<_PropertyWithRooms>> _load() async {
    final repo = context.read<PropertyRepository>();
    final profile = context.read<AppSession>().profile;
    if (profile == null) return <_PropertyWithRooms>[];
    final List<Property> props = await repo.getProperties(profile.id);
    final List<_PropertyWithRooms> result = <_PropertyWithRooms>[];
    for (final Property property in props) {
      final List<Room> rooms = await repo.getRooms(property.id);
      result.add(_PropertyWithRooms(property, rooms));
    }
    return result;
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
            child: FutureBuilder<List<_PropertyWithRooms>>(
              future: _future,
              builder:
                  (
                    BuildContext context,
                    AsyncSnapshot<List<_PropertyWithRooms>> snapshot,
                  ) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final List<_PropertyWithRooms> items =
                        snapshot.data ?? const <_PropertyWithRooms>[];
                    if (items.isEmpty) {
                      return EmptyState(
                        icon: Icons.apartment_rounded,
                        title: 'No properties yet',
                        message: 'Create your first property to start adding rooms and tenants.',
                        action: AppButton(
                          label: 'Add property',
                          icon: Icons.add_home_outlined,
                          onPressed: () => widget.onSoon('Add property'),
                        ),
                      );
                    }
                    return ListView(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                      children: <Widget>[
                        for (final _PropertyWithRooms item
                            in items) ...<Widget>[
                          _PropertyCard(
                            item: item,
                            onTap: () => widget.onSoon('Property details'),
                          ),
                          const SizedBox(height: 12),
                        ],
                        const SizedBox(height: 4),
                        AppButton(
                          label: 'Add property',
                          icon: Icons.add_home_outlined,
                          variant: AppButtonVariant.secondary,
                          expand: true,
                          onPressed: () => widget.onSoon('Add property'),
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
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.textSecondary,
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (item.rooms.isEmpty)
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
