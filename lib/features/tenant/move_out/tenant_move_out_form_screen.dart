import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app/state/app_session.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_dropdown_field.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/info_row.dart';
import '../../../data/models/move_out_request.dart';
import '../../../data/models/occupancy_group.dart';
import '../../../data/models/occupancy_member.dart';
import '../../../data/repositories/occupancy_repository.dart';
import '../../../data/repositories/repository_exception.dart';
import '../../auth/widgets/auth_scaffold.dart';

class TenantMoveOutFormScreen extends StatefulWidget {
  const TenantMoveOutFormScreen({super.key});

  @override
  State<TenantMoveOutFormScreen> createState() =>
      _TenantMoveOutFormScreenState();
}

class _TenantMoveOutFormScreenState extends State<TenantMoveOutFormScreen> {
  final TextEditingController _otherReasonController = TextEditingController();
  final TextEditingController _messageController = TextEditingController();

  OccupancyGroup? _group;
  OccupancyMember? _viewer;
  String? _reason;
  DateTime _departureAt = DateTime.now().add(const Duration(days: 7));
  bool _loading = true;
  bool _saving = false;
  bool _touched = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    final DateTime future = DateTime.now().add(const Duration(days: 7));
    _departureAt = DateTime(future.year, future.month, future.day, 12, 0);
    _load();
  }

  @override
  void dispose() {
    _otherReasonController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final String? profileId = context.read<AppSession>().profile?.id;
    OccupancyGroup? group;
    OccupancyMember? viewer;
    if (profileId != null) {
      final OccupancyRepository repo = context.read<OccupancyRepository>();
      group = await repo.getActiveGroupForTenant(profileId);
      if (group != null) {
        final List<OccupancyMember> members = await repo.getMembersForGroup(
          group.id,
        );
        for (final OccupancyMember member in members) {
          if (member.tenantProfileId == profileId && member.isActive) {
            viewer = member;
            break;
          }
        }
      }
    }
    if (!mounted) return;
    setState(() {
      _loading = false;
      _group = group;
      _viewer = viewer;
    });
  }

  Future<void> _pickDate() async {
    final DateTime now = DateTime.now();
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _departureAt,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _departureAt = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _departureAt.hour,
        _departureAt.minute,
      );
      _errorText = null;
    });
  }

  Future<void> _pickTime() async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_departureAt),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _departureAt = DateTime(
        _departureAt.year,
        _departureAt.month,
        _departureAt.day,
        picked.hour,
        picked.minute,
      );
      _errorText = null;
    });
  }

  bool _isValidFuture() => _departureAt.isAfter(DateTime.now());

  bool _needsOther() => _reason == 'Other';

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _touched = true;
      _errorText = null;
    });
    final OccupancyGroup? group = _group;
    final OccupancyMember? viewer = _viewer;
    if (group == null ||
        viewer == null ||
        viewer.membershipType != MemberType.additional) {
      return;
    }
    if (!_isValidFuture()) {
      setState(() {
        _errorText =
            'The requested departure date and time must be in the future.';
      });
      return;
    }
    if (_needsOther() && _otherReasonController.text.trim().isEmpty) {
      setState(() {
        _errorText = 'Please specify the other reason for moving out.';
      });
      return;
    }
    setState(() => _saving = true);
    try {
      final String? profileId = context.read<AppSession>().profile?.id;
      if (profileId == null) {
        throw const RepositoryException('Sign in again to submit a request.');
      }
      await context.read<OccupancyRepository>().submitMoveOutRequest(
        groupId: group.id,
        tenantProfileId: profileId,
        requestedDepartureAt: _departureAt,
        reasonOption: _reason,
        otherReason: _needsOther() ? _otherReasonController.text : null,
        message: _messageController.text,
      );
      if (!mounted) return;
      context.pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorText = error is RepositoryException
            ? error.message
            : 'Could not submit the request. Please try again.';
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final OccupancyGroup? group = _group;
    final OccupancyMember? viewer = _viewer;
    final bool eligible =
        group != null &&
        viewer != null &&
        viewer.membershipType == MemberType.additional;
    final bool dateValid = _isValidFuture();
    final bool otherValid =
        !_needsOther() || _otherReasonController.text.trim().isNotEmpty;
    final bool valid = eligible && dateValid && otherValid;
    final String? viewerName =
        context.watch<AppSession>().profile?.displayName ?? viewer?.displayName;

    return AuthScaffold(
      onBack: () => context.pop(),
      title: 'Request move-out',
      subtitle: 'Submit a move-out request for Owner review. Your membership stays active while the request is pending or scheduled.',
      child: _loading
          ? const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: CircularProgressIndicator()),
            )
          : !eligible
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
                    group == null
                        ? 'No active occupancy group was found for your account. Move-out requests require an active group.'
                        : 'Only an Additional Tenant can submit a move-out request. As the Designated Tenant, coordinate with your Owner if you need to end your occupancy.',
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
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 10),
                        child: Divider(height: 1),
                      ),
                      InfoRow(
                        icon: Icons.person_outline_rounded,
                        label: 'Requesting tenant',
                        value:
                            '${viewerName ?? viewer.displayName} · Additional Tenant',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: _PickerField(
                        label: 'Requested departure date',
                        value: AppFormat.date(_departureAt),
                        icon: Icons.calendar_today_outlined,
                        onTap: _pickDate,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _PickerField(
                        label: 'Time (PHT)',
                        value: AppFormat.timePht(_departureAt),
                        icon: Icons.schedule_rounded,
                        onTap: _pickTime,
                      ),
                    ),
                  ],
                ),
                if (!dateValid) ...<Widget>[
                  const SizedBox(height: 6),
                  const Text(
                    'Choose a departure date and time in the future.',
                    style: TextStyle(
                      fontFamily: AppTypography.family,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: AppColors.dangerText,
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                Text(
                  'The requested departure must be strictly in the future. If the Owner approves a different schedule, the adjusted time becomes the effective departure.',
                  style: AppTypography.bodySmall.copyWith(height: 1.4),
                ),
                const SizedBox(height: 16),
                AppDropdownField<String>(
                  label: 'Reason for moving out (optional)',
                  hint: 'Select a reason if you wish to share it',
                  value: _reason,
                  prefixIcon: Icons.list_alt_outlined,
                  items: moveOutReasonOptions
                      .map(
                        (String option) => DropdownMenuItem<String>(
                          value: option,
                          child: Text(option),
                        ),
                      )
                      .toList(),
                  onChanged: (String? value) => setState(() {
                    _reason = value;
                    _errorText = null;
                  }),
                ),
                if (_reason != null)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: _saving
                          ? null
                          : () => setState(() {
                              _reason = null;
                              _errorText = null;
                            }),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.olive,
                      ),
                      child: const Text(
                        'Clear reason',
                        style: TextStyle(
                          fontFamily: AppTypography.family,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                if (_needsOther()) ...<Widget>[
                  AppTextField(
                    label: 'Specify other reason (required)',
                    hint: 'Briefly describe your reason',
                    controller: _otherReasonController,
                    prefixIcon: Icons.edit_note_rounded,
                    maxLength: 200,
                    errorText:
                        _touched && _otherReasonController.text.trim().isEmpty
                        ? 'Please specify the other reason.'
                        : null,
                    onChanged: (_) => setState(() => _errorText = null),
                  ),
                  const SizedBox(height: 12),
                ],
                AppTextField(
                  label: 'Message to Owner (optional)',
                  hint: 'Add any helpful context for your Owner.',
                  controller: _messageController,
                  maxLines: 3,
                  maxLength: 500,
                  onChanged: (_) => setState(() => _errorText = null),
                ),
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceVariant,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Your reason and message are private to you and your Owner. Do not include passwords or unnecessary sensitive information. If you do not acknowledge an adjusted schedule, the approved departure still proceeds on schedule.',
                    style: AppTypography.bodySmall.copyWith(height: 1.45),
                  ),
                ),
                if (_errorText != null) ...<Widget>[
                  const SizedBox(height: 12),
                  InlineError(message: _errorText!),
                ],
                const SizedBox(height: 20),
                AppButton(
                  label: 'Submit move-out request',
                  expand: true,
                  isLoading: _saving,
                  onPressed: valid && !_saving ? _submit : null,
                ),
              ],
            ),
    );
  }
}

class _PickerField extends StatelessWidget {
  const _PickerField({
    required this.label,
    required this.value,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: const TextStyle(
            fontFamily: AppTypography.family,
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        Material(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Container(
              height: 54,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.outline),
              ),
              child: Row(
                children: <Widget>[
                  Icon(icon, size: 18, color: AppColors.olive),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      value,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: AppTypography.family,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
