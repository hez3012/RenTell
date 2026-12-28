import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app/state/app_session.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_text_field.dart';
import '../../data/repositories/auth_repository.dart';
import 'widgets/auth_scaffold.dart';

class ProfileSetupScreen extends StatefulWidget {
  const ProfileSetupScreen({super.key});

  @override
  State<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends State<ProfileSetupScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _contactController = TextEditingController();
  late final TextEditingController _emailController;

  bool _loading = false;
  bool _nameTouched = false;
  bool _contactTouched = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController(
      text: context.read<AppSession>().draftEmail ?? '',
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _contactController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _errorText = null;
      _nameTouched = true;
      _contactTouched = true;
    });
    try {
      await context.read<AppSession>().completeRegistration(
        displayName: _nameController.text.trim(),
        contactNumber: _contactController.text.trim(),
      );
      if (!mounted) return;
      final bool? isOwner = context.read<AppSession>().profile?.isOwner;
      context.go(isOwner == true ? '/owner/onboarding' : '/tenant/join');
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorText = error is AuthException
            ? error.message
            : 'Registration failed. Please try again.';
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final String? nameError = _nameTouched
        ? Validators.requiredText(
            _nameController.text,
            message: 'Display name is required.',
          )
        : null;
    final String? contactError = _contactTouched
        ? Validators.contactNumber(_contactController.text)
        : null;
    final bool nameValid =
        Validators.requiredText(_nameController.text) == null;
    final bool contactValid =
        Validators.contactNumber(_contactController.text) == null;
    final int completed =
        1 + (nameValid ? 1 : 0) + (contactValid ? 1 : 0); // email + fields
    final double progress = completed / 4;
    final int percent = (progress * 100).round();
    final bool canSubmit = nameValid && contactValid && !_loading;

    return AuthScaffold(
      onBack: () => context.pop(),
      title: 'Complete your profile',
      subtitle: 'Tell us how you’ll appear in RenTell. Your Google email is read-only.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Center(
            child: Column(
              children: <Widget>[
                InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: () {
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Profile photo upload arrives with Supabase Storage integration.',
                          ),
                        ),
                      );
                  },
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: <Widget>[
                      const CircleAvatar(
                        radius: 40,
                        backgroundColor: AppColors.limeCream,
                        child: Icon(
                          Icons.person_rounded,
                          size: 40,
                          color: AppColors.forestDeep,
                        ),
                      ),
                      Positioned(
                        right: -2,
                        bottom: -2,
                        child: Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: AppColors.limeNeon,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppColors.background,
                              width: 2,
                            ),
                          ),
                          child: const Icon(
                            Icons.add_a_photo_outlined,
                            size: 14,
                            color: AppColors.cyberInk,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Text('Add photo (optional)', style: AppTypography.bodySmall),
              ],
            ),
          ),
          const SizedBox(height: 18),
          AppTextField(
            label: 'Display name',
            hint: 'e.g. Nena Reyes',
            controller: _nameController,
            prefixIcon: Icons.badge_outlined,
            errorText: nameError,
            textInputAction: TextInputAction.next,
            onChanged: (_) {
              setState(() {
                _nameTouched = true;
                _errorText = null;
              });
            },
          ),
          const SizedBox(height: 14),
          AppTextField(
            label: 'Contact number',
            hint: 'e.g. 0917 555 0142',
            controller: _contactController,
            prefixIcon: Icons.phone_outlined,
            keyboardType: TextInputType.phone,
            errorText: contactError,
            textInputAction: TextInputAction.done,
            onChanged: (_) {
              setState(() {
                _contactTouched = true;
                _errorText = null;
              });
            },
          ),
          const SizedBox(height: 14),
          AppTextField(
            label: 'Email address (read-only)',
            controller: _emailController,
            prefixIcon: Icons.mail_outline_rounded,
            readOnly: true,
            suffix: const Icon(
              Icons.lock_outline_rounded,
              size: 18,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.surfaceVariant,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    const Text(
                      'Profile completeness',
                      style: TextStyle(
                        fontFamily: AppTypography.family,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '$completed of 4 · $percent%',
                      style: const TextStyle(
                        fontFamily: AppTypography.family,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.olive,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 6,
                    backgroundColor: AppColors.limeCream,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      AppColors.olive,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Profile photo is optional and never blocks access.',
                  style: AppTypography.bodySmall.copyWith(fontSize: 11.5),
                ),
              ],
            ),
          ),
          if (_errorText != null) ...<Widget>[
            const SizedBox(height: 14),
            InlineError(message: _errorText!),
          ],
          const SizedBox(height: 20),
          AppButton(
            label: 'Continue',
            expand: true,
            isLoading: _loading,
            onPressed: canSubmit ? _submit : null,
          ),
        ],
      ),
    );
  }
}
