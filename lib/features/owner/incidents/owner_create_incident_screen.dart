import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app/state/app_session.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_dropdown_field.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../data/models/incident.dart';
import '../../../data/models/occupancy_group.dart';
import '../../../data/repositories/incident_repository.dart';
import '../../../data/repositories/occupancy_repository.dart';
import '../../../data/repositories/repository_exception.dart';
import '../../auth/widgets/auth_scaffold.dart';

class OwnerCreateIncidentScreen extends StatefulWidget {
  const OwnerCreateIncidentScreen({super.key});

  @override
  State<OwnerCreateIncidentScreen> createState() =>
      _OwnerCreateIncidentScreenState();
}

class _OwnerCreateIncidentScreenState extends State<OwnerCreateIncidentScreen> {
  final TextEditingController _otherController = TextEditingController();
  final TextEditingController _locationController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();

  List<OccupancyGroup> _groups = const <OccupancyGroup>[];
  String? _groupId;
  IncidentCategory? _category;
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
    _otherController.dispose();
    _locationController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final OccupancyRepository occupancyRepo = context
        .read<OccupancyRepository>();
    final String? ownerId = context.read<AppSession>().profile?.id;
    final List<OccupancyGroup> groups = ownerId == null
        ? const <OccupancyGroup>[]
        : await occupancyRepo.getGroupsForOwner(ownerId);
    if (!mounted) return;
    final List<OccupancyGroup> active = groups
        .where((OccupancyGroup g) => g.status == OccupancyStatus.active)
        .toList();
    setState(() {
      _loading = false;
      _groups = active;
      if (active.isNotEmpty) _groupId = active.first.id;
    });
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _touched = true;
      _errorText = null;
    });
    final bool needsOther = _category == IncidentCategory.other;
    final bool valid =
        _groupId != null &&
        _category != null &&
        Validators.requiredText(_descriptionController.text) == null &&
        (!needsOther || _otherController.text.trim().isNotEmpty);
    if (!valid) return;

    setState(() => _saving = true);
    try {
      final String reporter =
          context.read<AppSession>().profile?.displayName ?? 'Owner';
      await context.read<IncidentRepository>().createIncident(
        groupId: _groupId!,
        category: _category!,
        otherCategoryDetails: needsOther ? _otherController.text : null,
        locationArea: _locationController.text,
        description: _descriptionController.text,
        reportedByName: reporter,
      );
      if (!mounted) return;
      context.pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorText = error is RepositoryException
            ? error.message
            : 'Could not submit the report. Please try again.';
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool needsOther = _category == IncidentCategory.other;
    final bool valid =
        _groupId != null &&
        _category != null &&
        Validators.requiredText(_descriptionController.text) == null &&
        (!needsOther || _otherController.text.trim().isNotEmpty);

    return AuthScaffold(
      onBack: () => context.pop(),
      title: 'Report an incident',
      subtitle: 'Documents an observation or concern for an active occupancy group. A report does not determine fault or liability.',
      child: _loading
          ? const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: CircularProgressIndicator()),
            )
          : _groups.isEmpty
          ? EmptyState(
              icon: Icons.campaign_outlined,
              title: 'No active occupancy groups',
              message: 'Incident reports can only be created for active occupancy groups. Accept an enrollment request or activate a setup group first.',
              action: AppButton(
                label: 'Back',
                variant: AppButtonVariant.secondary,
                onPressed: () => context.pop(),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                AppDropdownField<String>(
                  label: 'Occupancy group',
                  hint: 'Select an active group',
                  value: _groupId,
                  prefixIcon: Icons.groups_outlined,
                  items: _groups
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
                AppDropdownField<IncidentCategory>(
                  label: 'Category',
                  hint: 'Select a category',
                  value: _category,
                  prefixIcon: Icons.category_outlined,
                  items: IncidentCategory.values
                      .map(
                        (IncidentCategory c) =>
                            DropdownMenuItem<IncidentCategory>(
                              value: c,
                              child: Text(c.label),
                            ),
                      )
                      .toList(),
                  onChanged: (IncidentCategory? value) =>
                      setState(() => _category = value),
                  errorText: _touched && _category == null
                      ? 'Category is required.'
                      : null,
                ),
                if (needsOther) ...<Widget>[
                  const SizedBox(height: 14),
                  AppTextField(
                    label: 'Specify other concern',
                    hint: 'Describe the concern type',
                    controller: _otherController,
                    prefixIcon: Icons.edit_note_rounded,
                    errorText: _touched && _otherController.text.trim().isEmpty
                        ? 'Please specify the other concern.'
                        : null,
                    onChanged: (_) => setState(() => _errorText = null),
                  ),
                ],
                const SizedBox(height: 14),
                AppTextField(
                  label: 'Location / area (optional)',
                  hint: 'e.g. Comfort room, Kitchen, Window',
                  controller: _locationController,
                  prefixIcon: Icons.location_on_outlined,
                ),
                const SizedBox(height: 14),
                AppTextField(
                  label: 'Description',
                  hint: 'Describe what you observed or what needs attention.',
                  controller: _descriptionController,
                  maxLines: 4,
                  maxLength: 1000,
                  errorText:
                      _touched &&
                          Validators.requiredText(
                                _descriptionController.text,
                              ) !=
                              null
                      ? 'Description is required.'
                      : null,
                  onChanged: (_) => setState(() => _errorText = null),
                ),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceVariant,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Reports are visible to the Owner and all active members of the group. Photograph attachments arrive with Supabase Storage integration.',
                    style: AppTypography.bodySmall.copyWith(height: 1.45),
                  ),
                ),
                if (_errorText != null) ...<Widget>[
                  const SizedBox(height: 12),
                  InlineError(message: _errorText!),
                ],
                const SizedBox(height: 20),
                AppButton(
                  label: 'Submit report',
                  expand: true,
                  isLoading: _saving,
                  onPressed: valid && !_saving ? _submit : null,
                ),
              ],
            ),
    );
  }
}
