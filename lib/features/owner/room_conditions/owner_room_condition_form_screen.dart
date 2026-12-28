import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app/state/app_session.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/status_mappers.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_dropdown_field.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../data/models/occupancy_group.dart';
import '../../../data/models/room_condition.dart';
import '../../../data/repositories/occupancy_repository.dart';
import '../../../data/repositories/repository_exception.dart';
import '../../../data/repositories/room_condition_repository.dart';
import '../../auth/widgets/auth_scaffold.dart';

class _EditableItem {
  _EditableItem({
    String name = '',
    String notes = '',
    this.condition = RoomItemCondition.good,
  }) : nameController = TextEditingController(text: name),
       notesController = TextEditingController(text: notes);

  factory _EditableItem.fromItem(RoomConditionItem item) => _EditableItem(
    name: item.itemName,
    notes: item.notes ?? '',
    condition: item.condition,
  );

  final TextEditingController nameController;
  final TextEditingController notesController;
  RoomItemCondition condition;

  void dispose() {
    nameController.dispose();
    notesController.dispose();
  }
}

class OwnerRoomConditionFormScreen extends StatefulWidget {
  const OwnerRoomConditionFormScreen({super.key, this.recordId});

  final String? recordId;

  bool get isEdit => recordId != null;

  @override
  State<OwnerRoomConditionFormScreen> createState() =>
      _OwnerRoomConditionFormScreenState();
}

class _OwnerRoomConditionFormScreenState
    extends State<OwnerRoomConditionFormScreen> {
  final TextEditingController _generalNotesController = TextEditingController();
  final List<_EditableItem> _items = <_EditableItem>[];

  RoomConditionRecord? _record;
  List<OccupancyGroup> _eligibleGroups = const <OccupancyGroup>[];
  String? _groupId;
  bool _loading = true;
  bool _saving = false;
  bool _touched = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _generalNotesController.dispose();
    for (final _EditableItem item in _items) {
      item.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final RoomConditionRepository conditionRepo = context
        .read<RoomConditionRepository>();
    final OccupancyRepository occupancyRepo = context
        .read<OccupancyRepository>();
    final String? ownerId = context.read<AppSession>().profile?.id;

    if (widget.isEdit) {
      final RoomConditionRecord? record = await conditionRepo.getRecordById(
        widget.recordId!,
      );
      final List<RoomConditionItem> items = record == null
          ? const <RoomConditionItem>[]
          : await conditionRepo.getItemsForRecord(record.id);
      if (!mounted) return;
      setState(() {
        _loading = false;
        _record = record;
        if (record != null) {
          _generalNotesController.text = record.generalNotes ?? '';
          _items.addAll(items.map(_EditableItem.fromItem));
        } else {
          _errorText = 'Room condition record not found.';
        }
      });
      return;
    }

    final List<OccupancyGroup> groups = ownerId == null
        ? const <OccupancyGroup>[]
        : await occupancyRepo.getGroupsForOwner(ownerId);
    final List<OccupancyGroup> eligible = <OccupancyGroup>[];
    for (final OccupancyGroup group in groups) {
      if (group.status != OccupancyStatus.setup &&
          group.status != OccupancyStatus.active) {
        continue;
      }
      final RoomConditionRecord? existing = await conditionRepo
          .getInitialRecordForGroup(group.id);
      if (existing == null) eligible.add(group);
    }
    if (!mounted) return;
    setState(() {
      _loading = false;
      _eligibleGroups = eligible;
      _groupId = eligible.isEmpty ? null : eligible.first.id;
    });
  }

  void _addItem() {
    if (_items.length >= 50) return;
    setState(() {
      _items.add(_EditableItem());
      _errorText = null;
    });
  }

  void _removeItem(int index) {
    final _EditableItem item = _items.removeAt(index);
    item.dispose();
    setState(() => _errorText = null);
  }

  Future<void> _save({required bool publish}) async {
    FocusScope.of(context).unfocus();
    setState(() {
      _touched = true;
      _errorText = null;
    });
    if (!widget.isEdit && _groupId == null) {
      setState(() => _errorText = 'Select an occupancy group.');
      return;
    }
    for (final _EditableItem item in _items) {
      if (item.nameController.text.trim().isEmpty) {
        setState(() => _errorText = 'Every item needs a name.');
        return;
      }
    }
    if (publish && _items.isEmpty) {
      setState(() => _errorText = 'Add at least one item before publishing.');
      return;
    }
    if (widget.isEdit) {
      final RoomConditionStatus? status = _record?.status;
      if (status != RoomConditionStatus.draft &&
          status != RoomConditionStatus.awaitingAcknowledgment) {
        setState(
          () => _errorText = 'This record is locked and cannot be edited.',
        );
        return;
      }
    }
    setState(() => _saving = true);
    try {
      final RoomConditionRepository repo = context
          .read<RoomConditionRepository>();
      final List<RoomConditionItem> items = _items
          .map(
            (_EditableItem e) => RoomConditionItem(
              id: '',
              recordId: '',
              itemName: e.nameController.text,
              condition: e.condition,
              notes: e.notesController.text,
            ),
          )
          .toList();
      RoomConditionRecord saved = await repo.saveRecord(
        recordId: widget.recordId,
        groupId: _groupId ?? _record!.groupId,
        generalNotes: _generalNotesController.text,
        items: items,
      );
      if (publish) {
        saved = await repo.publishRecord(saved.id);
      }
      if (!mounted) return;
      context.pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorText = error is RepositoryException
            ? error.message
            : 'Could not save the room condition record. Please try again.';
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final RoomConditionRecord? record = _record;
    final bool locked =
        widget.isEdit &&
        record != null &&
        record.status != RoomConditionStatus.draft &&
        record.status != RoomConditionStatus.awaitingAcknowledgment;

    return AuthScaffold(
      onBack: () => context.pop(),
      title: widget.isEdit
          ? 'Edit room condition record'
          : 'New room condition record',
      subtitle: 'Record the initial condition of the room and its existing contents. Publishing shares it with the active group so the Designated Tenant can acknowledge it.',
      child: _loading
          ? const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: CircularProgressIndicator()),
            )
          : locked
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const InlineError(
                  message: 'This record is locked and cannot be edited. Acknowledged records are immutable; new issues belong in incident reports.',
                ),
                const SizedBox(height: 16),
                AppButton(
                  label: 'Back',
                  variant: AppButtonVariant.secondary,
                  expand: true,
                  onPressed: () => context.pop(),
                ),
              ],
            )
          : !widget.isEdit && _eligibleGroups.isEmpty
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceVariant,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    'No eligible occupancy groups. Every Setup or Active group already has an initial room condition record, or there are no setup/active groups yet.',
                    style: AppTypography.bodySmall.copyWith(height: 1.45),
                  ),
                ),
                const SizedBox(height: 16),
                AppButton(
                  label: 'Back',
                  variant: AppButtonVariant.secondary,
                  expand: true,
                  onPressed: () => context.pop(),
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (widget.isEdit && record != null) ...<Widget>[
                  AppCard(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: <Widget>[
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
                              Text(
                                record.roomLabel,
                                style: AppTypography.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        StatusPill(
                          label: record.status.label,
                          tone: conditionTone(record.status),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                ] else ...<Widget>[
                  AppDropdownField<String>(
                    label: 'Occupancy group',
                    hint: 'Select a setup or active group',
                    value: _groupId,
                    prefixIcon: Icons.groups_outlined,
                    items: _eligibleGroups
                        .map(
                          (OccupancyGroup g) => DropdownMenuItem<String>(
                            value: g.id,
                            child: Text('${g.groupName} · ${g.roomLabel}'),
                          ),
                        )
                        .toList(),
                    onChanged: (String? value) =>
                        setState(() => _groupId = value),
                    errorText: _touched && _groupId == null
                        ? 'Select an occupancy group.'
                        : null,
                  ),
                  const SizedBox(height: 14),
                ],
                AppTextField(
                  label: 'General notes (optional)',
                  hint: 'e.g. Move-in inspection for Santos Family.',
                  controller: _generalNotesController,
                  maxLines: 2,
                  maxLength: 500,
                ),
                const SizedBox(height: 16),
                Row(
                  children: <Widget>[
                    Text(
                      'Items',
                      style: AppTypography.title.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '${_items.length} / 50',
                      style: AppTypography.bodySmall,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (_items.isEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceVariant,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      'No items yet. Add at least one item before publishing. A draft can be saved with zero items.',
                      style: AppTypography.bodySmall.copyWith(height: 1.45),
                    ),
                  )
                else
                  for (int i = 0; i < _items.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _ItemEditorCard(
                        item: _items[i],
                        index: i,
                        onRemove: () => _removeItem(i),
                        onChanged: () => setState(() {}),
                      ),
                    ),
                const SizedBox(height: 4),
                AppButton(
                  label: 'Add item',
                  icon: Icons.add_rounded,
                  variant: AppButtonVariant.secondary,
                  expand: true,
                  onPressed: _saving || _items.length >= 50 ? null : _addItem,
                ),
                if (_errorText != null) ...<Widget>[
                  const SizedBox(height: 14),
                  InlineError(message: _errorText!),
                ],
                const SizedBox(height: 20),
                if (widget.isEdit &&
                    record?.status ==
                        RoomConditionStatus.awaitingAcknowledgment)
                  AppButton(
                    label: 'Save changes',
                    expand: true,
                    isLoading: _saving,
                    onPressed: _saving ? null : () => _save(publish: false),
                  )
                else
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: AppButton(
                          label: 'Save draft',
                          variant: AppButtonVariant.secondary,
                          onPressed: _saving
                              ? null
                              : () => _save(publish: false),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: AppButton(
                          label: 'Publish',
                          isLoading: _saving,
                          onPressed: _saving
                              ? null
                              : () => _save(publish: true),
                        ),
                      ),
                    ],
                  ),
                const SizedBox(height: 10),
                Text(
                  widget.isEdit &&
                          record?.status ==
                              RoomConditionStatus.awaitingAcknowledgment
                      ? 'This record is still awaiting acknowledgment. Changes update the published record until the Designated Tenant acknowledges it.'
                      : 'Publishing requires at least one item and makes the record visible to all active group members. Once acknowledged, the record is locked.',
                  style: AppTypography.bodySmall.copyWith(height: 1.45),
                ),
              ],
            ),
    );
  }
}

class _ItemEditorCard extends StatelessWidget {
  const _ItemEditorCard({
    required this.item,
    required this.index,
    required this.onRemove,
    required this.onChanged,
  });

  final _EditableItem item;
  final int index;
  final VoidCallback onRemove;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                'Item ${index + 1}',
                style: const TextStyle(
                  fontFamily: AppTypography.family,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.0,
                  color: AppColors.olive,
                ),
              ),
              const Spacer(),
              IconButton(
                tooltip: 'Remove item',
                onPressed: onRemove,
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  size: 20,
                  color: AppColors.dangerText,
                ),
              ),
            ],
          ),
          AppTextField(
            label: 'Item name',
            hint: 'e.g. Electric fan',
            controller: item.nameController,
            onChanged: (_) => onChanged(),
          ),
          const SizedBox(height: 10),
          AppDropdownField<RoomItemCondition>(
            label: 'Condition',
            value: item.condition,
            items: RoomItemCondition.values
                .map(
                  (RoomItemCondition c) => DropdownMenuItem<RoomItemCondition>(
                    value: c,
                    child: Text(c.label),
                  ),
                )
                .toList(),
            onChanged: (RoomItemCondition? value) {
              if (value == null) return;
              item.condition = value;
              onChanged();
            },
          ),
          const SizedBox(height: 10),
          AppTextField(
            label: 'Notes (optional)',
            hint: 'e.g. Minor scratch on the seat.',
            controller: item.notesController,
            maxLines: 2,
            maxLength: 200,
          ),
        ],
      ),
    );
  }
}
