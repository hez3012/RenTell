import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app/state/app_session.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_text_field.dart';
import '../../data/models/user_profile.dart';
import '../../data/repositories/auth_repository.dart';
import 'widgets/auth_scaffold.dart';
import 'widgets/password_checklist.dart';

class CreatePasswordScreen extends StatefulWidget {
  const CreatePasswordScreen({super.key});

  @override
  State<CreatePasswordScreen> createState() => _CreatePasswordScreenState();
}

class _CreatePasswordScreenState extends State<CreatePasswordScreen> {
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmController = TextEditingController();
  PasswordRules _rules = PasswordRules.evaluate('', '');
  bool _submitting = false;
  String? _errorText;

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit(String email) async {
    FocusScope.of(context).unfocus();
    setState(() {
      _submitting = true;
      _errorText = null;
    });
    try {
      await context.read<AppSession>().prepareRegistrationPassword(
        _passwordController.text,
      );
      if (!mounted) return;
      context.push('/register/profile');
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorText = error is AuthException
            ? error.message
            : 'Could not save your password. Please try again.';
      });
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppSession session = context.watch<AppSession>();
    final AppRole role = session.draftRole ?? AppRole.owner;
    final String email = session.draftEmail ?? session.mockEmailForRole(role);
    final String password = _passwordController.text;
    final String confirm = _confirmController.text;
    final bool matches = confirm.isNotEmpty && confirm == password;
    final bool canContinue = _rules.isValid && matches;

    return AuthScaffold(
      onBack: () {
        context.read<AppSession>().cancelRegistration();
        context.pop();
      },
      title: 'Create your RenTell password',
      subtitle: 'After registering with Google, you create a separate password for future logins.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.outline),
            ),
            child: Row(
              children: <Widget>[
                const Icon(
                  Icons.mail_outline_rounded,
                  size: 20,
                  color: AppColors.olive,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'REGISTERING AS ${role.label.toUpperCase()}',
                        style: const TextStyle(
                          fontFamily: AppTypography.family,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.0,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        email,
                        style: const TextStyle(
                          fontFamily: AppTypography.family,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          AppTextField(
            label: 'New password',
            hint: 'Create a strong password',
            controller: _passwordController,
            obscureText: true,
            prefixIcon: Icons.lock_outline_rounded,
            textInputAction: TextInputAction.next,
            onChanged: (String value) {
              setState(() {
                _rules = PasswordRules.evaluate(value, email);
              });
            },
          ),
          const SizedBox(height: 12),
          PasswordChecklist(rules: _rules),
          const SizedBox(height: 16),
          AppTextField(
            label: 'Confirm password',
            hint: 'Re-enter your password',
            controller: _confirmController,
            obscureText: true,
            prefixIcon: Icons.lock_outline_rounded,
            textInputAction: TextInputAction.done,
            errorText: confirm.isNotEmpty && !matches
                ? 'Passwords do not match.'
                : null,
            onChanged: (_) => setState(() {}),
          ),
          if (_errorText != null) ...<Widget>[
            const SizedBox(height: 12),
            InlineError(message: _errorText!),
          ],
          const SizedBox(height: 20),
          AppButton(
            label: 'Continue',
            expand: true,
            isLoading: _submitting,
            onPressed: canContinue && !_submitting
                ? () => _submit(email)
                : null,
          ),
          const SizedBox(height: 10),
          Text(
            'This password is separate from your Google account. You’ll use your email and this password to log in next time.',
            style: AppTypography.bodySmall.copyWith(height: 1.45),
          ),
        ],
      ),
    );
  }
}
