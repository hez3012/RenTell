import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../data/models/property.dart';
import '../../../data/models/room.dart';
import '../../../data/repositories/property_repository.dart';
import '../../../data/repositories/repository_exception.dart';
import '../../auth/widgets/auth_scaffold.dart';

class RoomFormScreen extends StatefulWidget {
  const RoomFormScreen({super.key, this.propertyId, this.roomId})
    : assert(propertyId != null || roomId != null);

  final String? propertyId;
  final String? roomId;

  bool get isEdit => roomId != null;

  @override
  State<RoomFormScreen> createState() => _RoomFormScreenState();
}

class _RoomFormScreenState extends State<RoomFormScreen> {
  final TextEditingController _labelController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();

  Room? _room;
  Property? _property;
  String? _resolvedPropertyId;
  bool _loadingInitial = true;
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
    _labelController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final PropertyRepository repo = context.read<PropertyRepository>();
    String? propertyId = widget.propertyId;
    Room? room;
    if (widget.isEdit) {
      room = await repo.getRoom(widget.roomId!);
      propertyId = room?.propertyId;
    }
    final Property? property = propertyId == null
        ? null
        : await repo.getProperty(propertyId);
    if (!mounted) return;
    setState(() {
      _loadingInitial = false;
      _room = room;
      _property = property;
      _resolvedPropertyId = propertyId;
      if (room != null) {
        _labelController.text = room.label;
        _descriptionController.text = room.description ?? '';
      }
      if (widget.isEdit && room == null) {
        _errorText = 'Room not found.';
      } else if (property == null) {
        _errorText = 'Property not found.';
      }
    });
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _touched = true;
      _errorText = null;
    });
    if (Validators.requiredText(_labelController.text) != null) return;

    setState(() => _saving = true);
    final PropertyRepository repo = context.read<PropertyRepository>();
    try {
      if (widget.isEdit) {
        await repo.updateRoom(
          _room!,
          label: _labelController.text,
          description: _descriptionController.text,
        );
      } else {
        await repo.createRoom(
          propertyId: _resolvedPropertyId!,
          label: _labelController.text,
          description: _descriptionController.text,
        );
      }
      if (!mounted) return;
      context.pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorText = error is RepositoryException
            ? error.message
            : 'Could not save the room. Please try again.';
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isEdit = widget.isEdit;
    final bool propertyArchived = _property?.status == PropertyStatus.archived;
    final bool labelValid =
        Validators.requiredText(_labelController.text) == null;
    final bool canSave =
        labelValid && !_saving && !_loadingInitial && !propertyArchived;

    return AuthScaffold(
      onBack: () => context.pop(),
      title: isEdit ? 'Edit room' : 'Add room',
      subtitle: _property == null
          ? 'Add a room to this property.'
          : '${_property!.name} · Room labels are unique within the property.',
      child: _loadingInitial
          ? const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: CircularProgressIndicator()),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (propertyArchived) ...<Widget>[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.warningBg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'This property is archived and read-only. Restore the property first.',
                      style: TextStyle(
                        fontFamily: AppTypography.family,
                        fontSize: 12.5,
                        height: 1.4,
                        fontWeight: FontWeight.w600,
                        color: AppColors.warningText,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                AppTextField(
                  label: 'Room label / number',
                  hint: 'e.g. Room 101',
                  controller: _labelController,
                  prefixIcon: Icons.meeting_room_outlined,
                  errorText:
                      _touched &&
                          Validators.requiredText(_labelController.text) != null
                      ? 'Room label is required.'
                      : null,
                  textInputAction: TextInputAction.next,
                  onChanged: (_) => setState(() => _errorText = null),
                ),
                const SizedBox(height: 14),
                AppTextField(
                  label: 'Description / notes (optional)',
                  hint: 'e.g. Corner room near the shared CR',
                  controller: _descriptionController,
                  maxLines: 2,
                  maxLength: 300,
                ),
                if (_errorText != null) ...<Widget>[
                  const SizedBox(height: 14),
                  InlineError(message: _errorText!),
                ],
                const SizedBox(height: 20),
                AppButton(
                  label: isEdit ? 'Save changes' : 'Create room',
                  expand: true,
                  isLoading: _saving,
                  onPressed: canSave ? _save : null,
                ),
              ],
            ),
    );
  }
}
