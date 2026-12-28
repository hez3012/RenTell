import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app/state/app_session.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../data/models/tenant_enrollment.dart';
import '../../../data/repositories/mock/mock_auth_repository.dart';
import '../../auth/widgets/auth_scaffold.dart';

class TenantJoinScreen extends StatefulWidget {
  const TenantJoinScreen({super.key});

  @override
  State<TenantJoinScreen> createState() => _TenantJoinScreenState();
}

class _TenantJoinScreenState extends State<TenantJoinScreen> {
  final TextEditingController _codeController = TextEditingController();
  bool _loading = false;
  String? _errorText;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final String code = _codeController.text.trim();
    if (code.isEmpty) {
      setState(() => _errorText = 'Enter your invitation code.');
      return;
    }
    setState(() {
      _loading = true;
      _errorText = null;
    });
    try {
      final AppSession session = context.read<AppSession>();
      final InvitationPreview? preview = await session.validateInvitationCode(
        code,
      );
      if (!mounted) return;
      if (preview == null) {
        setState(() => _errorText = 'Invalid or expired invitation code.');
        return;
      }
      context.push('/tenant/enrollment-info');
    } catch (_) {
      if (!mounted) return;
      setState(() => _errorText = 'Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppSession session = context.watch<AppSession>();
    final bool wasRejected =
        session.enrollment?.status == TenantEnrollmentStatus.rejected;

    return AuthScaffold(
      showLogo: true,
      title: 'Join your household',
      subtitle: 'Enter the invitation code from your boarding house Owner. Codes are 8 characters and expire after 7 days.',
      trailing: TextButton(
        onPressed: _loading ? null : () => session.signOut(),
        style: TextButton.styleFrom(
          foregroundColor: AppColors.olive,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          minimumSize: const Size(0, 36),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        child: const Text(
          'Sign out',
          style: TextStyle(
            fontFamily: AppTypography.family,
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (wasRejected) ...<Widget>[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.warningBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                'Your previous enrollment request was declined. Enter a new invitation code from your Owner.',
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
          const Text(
            'STEP 2 OF 3 · INVITATION',
            style: TextStyle(
              fontFamily: AppTypography.family,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.2,
              color: AppColors.olive,
            ),
          ),
          const SizedBox(height: 12),
          AppTextField(
            label: 'Invitation code',
            hint: 'XXXX-XXXX',
            controller: _codeController,
            prefixIcon: Icons.key_rounded,
            errorText: _errorText,
            textInputAction: TextInputAction.done,
            onChanged: (_) {
              if (_errorText != null) setState(() => _errorText = null);
            },
          ),
          const SizedBox(height: 8),
          Text(
            'Codes are case-insensitive. Spaces and dashes are ignored.',
            style: AppTypography.bodySmall.copyWith(height: 1.4),
          ),
          const SizedBox(height: 18),
          AppButton(
            label: 'Continue',
            expand: true,
            isLoading: _loading,
            onPressed: _loading ? null : _submit,
          ),
          const SizedBox(height: 22),
          AppCard(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Icon(
                  Icons.lightbulb_outline_rounded,
                  size: 20,
                  color: AppColors.olive,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Demo invitation code',
                        style: AppTypography.title.copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Use ${MockAuthRepository.demoInvitationCode} to preview joining Santos Family at Reyes Boarding House · Room 101.',
                        style: AppTypography.bodySmall.copyWith(height: 1.45),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
