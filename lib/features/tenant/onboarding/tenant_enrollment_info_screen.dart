import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app/state/app_session.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/info_row.dart';
import '../../../data/models/tenant_enrollment.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../auth/widgets/auth_scaffold.dart';

class TenantEnrollmentInfoScreen extends StatefulWidget {
  const TenantEnrollmentInfoScreen({super.key});

  @override
  State<TenantEnrollmentInfoScreen> createState() =>
      _TenantEnrollmentInfoScreenState();
}

class _TenantEnrollmentInfoScreenState
    extends State<TenantEnrollmentInfoScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _contactController = TextEditingController();
  final TextEditingController _messageController = TextEditingController();

  bool _loading = false;
  bool _nameTouched = false;
  bool _contactTouched = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    final profile = context.read<AppSession>().profile;
    if (profile != null) {
      _nameController.text = profile.displayName;
      _contactController.text = profile.contactNumber;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _contactController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _nameTouched = true;
      _contactTouched = true;
    });
    final String? nameError = Validators.requiredText(
      _nameController.text,
      message: 'Display name is required.',
    );
    final String? contactError = Validators.contactNumber(
      _contactController.text,
    );
    if (nameError != null || contactError != null) return;

    setState(() {
      _loading = true;
      _errorText = null;
    });
    try {
      final String message = _messageController.text.trim();
      await context.read<AppSession>().submitEnrollment(
        displayName: _nameController.text.trim(),
        contactNumber: _contactController.text.trim(),
        message: message.isEmpty ? null : message,
      );
      if (!mounted) return;
      context.go('/tenant/enrollment-status');
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorText = error is AuthException
            ? error.message
            : 'Could not submit your request. Please try again.';
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppSession session = context.watch<AppSession>();
    final InvitationPreview? preview = session.invitationPreview;
    if (preview == null) return const SizedBox.shrink();

    final String? nameError = _nameTouched
        ? Validators.requiredText(
            _nameController.text,
            message: 'Display name is required.',
          )
        : null;
    final String? contactError = _contactTouched
        ? Validators.contactNumber(_contactController.text)
        : null;
    final bool valid =
        Validators.requiredText(_nameController.text) == null &&
        Validators.contactNumber(_contactController.text) == null;

    return AuthScaffold(
      onBack: () => session.clearInvitationPreview(),
      title: 'Confirm your tenancy',
      subtitle: 'Check the household details from your invitation, then send your enrollment request to the Owner.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          AppCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  'YOU’RE JOINING',
                  style: TextStyle(
                    fontFamily: AppTypography.family,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.1,
                    color: AppColors.olive,
                  ),
                ),
                const SizedBox(height: 12),
                InfoRow(
                  icon: Icons.apartment_rounded,
                  label: 'Property',
                  value: preview.propertyName,
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Divider(height: 1),
                ),
                InfoRow(
                  icon: Icons.meeting_room_outlined,
                  label: 'Room',
                  value: preview.roomLabel,
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Divider(height: 1),
                ),
                InfoRow(
                  icon: Icons.groups_outlined,
                  label: 'Occupancy group',
                  value: preview.groupName,
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          AppTextField(
            label: 'Display name',
            controller: _nameController,
            prefixIcon: Icons.badge_outlined,
            errorText: nameError,
            textInputAction: TextInputAction.next,
            onChanged: (_) => setState(() {
              _nameTouched = true;
              _errorText = null;
            }),
          ),
          const SizedBox(height: 14),
          AppTextField(
            label: 'Contact number',
            controller: _contactController,
            prefixIcon: Icons.phone_outlined,
            keyboardType: TextInputType.phone,
            errorText: contactError,
            textInputAction: TextInputAction.next,
            onChanged: (_) => setState(() {
              _contactTouched = true;
              _errorText = null;
            }),
          ),
          const SizedBox(height: 14),
          AppTextField(
            label: 'Message to Owner (optional)',
            hint: 'e.g. I’m Jomar’s cousin — moving in next week.',
            controller: _messageController,
            maxLines: 3,
            maxLength: 300,
          ),
          const SizedBox(height: 6),
          Text(
            'No other mandatory tenancy fields — your invitation already links this property, room, and household.',
            style: AppTypography.bodySmall.copyWith(height: 1.45),
          ),
          if (_errorText != null) ...<Widget>[
            const SizedBox(height: 14),
            InlineError(message: _errorText!),
          ],
          const SizedBox(height: 20),
          AppButton(
            label: 'Submit enrollment request',
            expand: true,
            isLoading: _loading,
            onPressed: valid && !_loading ? _submit : null,
          ),
          const SizedBox(height: 8),
          AppButton(
            label: 'Use a different code',
            variant: AppButtonVariant.text,
            expand: true,
            onPressed: _loading ? null : session.clearInvitationPreview,
          ),
        ],
      ),
    );
  }
}
