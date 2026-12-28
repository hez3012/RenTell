import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app/state/app_session.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_dropdown_field.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/info_row.dart';
import '../../../data/models/incident.dart';
import '../../../data/models/occupancy_group.dart';
import '../../../data/repositories/incident_repository.dart';
import '../../../data/repositories/occupancy_repository.dart';
import '../../../data/repositories/repository_exception.dart';
import '../../auth/widgets/auth_scaffold.dart';

class TenantCreateIncidentScreen extends StatefulWidget {
  const TenantCreateIncidentScreen({super.key});

  @override
  State<TenantCreateIncidentScreen> createState() =>
      _TenantCreateIncidentScreenState();
}

class _TenantCreateIncidentScreenState
    extends State<TenantCreateIncidentScreen> {
  final TextEditingController _otherController = TextEditingController();
  final TextEditingController _locationController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();

  OccupancyGroup? _group;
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
    final String? profileId = context.read<AppSession>().profile?.id;
    final OccupancyGroup? group = profileId == null
        ? null
        : await context.read<OccupancyRepository>().getActiveGroupForTenant(
            profileId,
          );
    if (!mounted) return;
    setState(() {
      _loading = false;
      _group = group;
    });
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _touched = true;
      _errorText = null;
    });
    final OccupancyGroup? group = _group;
    final bool needsOther = _category == IncidentCategory.other;
    final bool valid =
        group != null &&
        _category != null &&
        Validators.requiredText(_descriptionController.text) == null &&
        (!needsOther || _otherController.text.trim().isNotEmpty);
    if (!valid) return;

    setState(() => _saving = true);
    try {
      final String reporter =
          context.read<AppSession>().profile?.displayName ?? 'Tenant';
      await context.read<IncidentRepository>().createIncident(
        groupId: group.id,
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
    final OccupancyGroup? group = _group;
    final bool valid =
        group != null &&
        _category != null &&
        Validators.requiredText(_descriptionController.text) == null &&
        (!needsOther || _otherController.text.trim().isNotEmpty);

    return AuthScaffold(
      onBack: () => context.pop(),
      title: 'Report a concern',
      subtitle: 'Share an observation or concern with your Owner and household. A report does not determine fault or liability.',
      child: _loading
          ? const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: CircularProgressIndicator()),
            )
          : group == null
          ? EmptyState(
              icon: Icons.campaign_outlined,
              title: 'No active occupancy group',
              message: 'Concern reports are available once your enrollment is approved and your occupancy group is active.',
              action: AppButton(
                label: 'Back',
                variant: AppButtonVariant.secondary,
                onPressed: () => context.pop(),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                AppCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: <Widget>[
                      InfoRow(
                        icon: Icons.groups_outlined,
                        label: 'Occupancy group',
                        value: group.groupName,
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 10),
                        child: Divider(height: 1),
                      ),
                      InfoRow(
                        icon: Icons.meeting_room_outlined,
                        label: 'Room',
                        value: group.roomLabel,
                      ),
                    ],
                  ),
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
                    'Concern reports are visible to your Owner and all active members of your household. Submitted reports cannot be edited or deleted. Photo attachments arrive with Supabase Storage integration.',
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
