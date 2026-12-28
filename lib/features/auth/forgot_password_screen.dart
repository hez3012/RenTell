import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app/state/app_session.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_text_field.dart';
import '../../data/repositories/auth_repository.dart';
import 'widgets/auth_scaffold.dart';
import 'widgets/password_checklist.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _codeController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmController = TextEditingController();

  int _step = 0;
  bool _loading = false;
  String? _errorText;
  PasswordRules _rules = PasswordRules.evaluate('', '');

  @override
  void dispose() {
    _emailController.dispose();
    _codeController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _sendCode() async {
    FocusScope.of(context).unfocus();
    final String? emailError = Validators.email(_emailController.text);
    if (emailError != null) {
      setState(() => _errorText = emailError);
      return;
    }
    setState(() {
      _loading = true;
      _errorText = null;
    });
    try {
      await context.read<AppSession>().authRepository.requestPasswordReset(
        _emailController.text.trim(),
      );
      if (!mounted) return;
      setState(() {
        _step = 1;
        _rules = PasswordRules.evaluate('', _emailController.text.trim());
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorText = error is AuthException
            ? error.message
            : 'Could not send the recovery code. Please try again.';
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _resetPassword() async {
    FocusScope.of(context).unfocus();
    final String code = _codeController.text.trim();
    final String password = _passwordController.text;
    if (code.isEmpty) {
      setState(() => _errorText = 'Enter the code from your email.');
      return;
    }
    if (!_rules.isValid) {
      setState(
        () => _errorText =
            'Your new password does not meet all the requirements yet.',
      );
      return;
    }
    if (password != _confirmController.text) {
      setState(() => _errorText = 'Passwords do not match.');
      return;
    }
    setState(() {
      _loading = true;
      _errorText = null;
    });
    try {
      await context.read<AppSession>().authRepository.resetPasswordWithOtp(
        email: _emailController.text.trim(),
        code: code,
        newPassword: password,
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _errorText = error is AuthException
            ? error.message
            : 'Could not reset your password. Please try again.';
      });
      return;
    }
    if (!mounted) return;
    setState(() => _loading = false);
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text('Password updated', style: AppTypography.h2),
          content: Text(
            'All active sessions were signed out. You can now log in with your new password.',
            style: AppTypography.body,
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                context.go('/login');
              },
              style: TextButton.styleFrom(foregroundColor: AppColors.olive),
              child: const Text(
                'Back to login',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool stepOne = _step == 1;
    return AuthScaffold(
      title: stepOne ? 'Enter your code' : 'Forgot password',
      subtitle: stepOne
          ? 'If that email is registered, a recovery code was sent to ${_emailController.text.trim()}. Enter it below with your new password.'
          : 'Enter your registered email and we’ll send a recovery code.',
      onBack: () {
        if (stepOne) {
          setState(() {
            _step = 0;
            _errorText = null;
          });
        } else if (context.canPop()) {
          context.pop();
        } else {
          context.go('/login');
        }
      },
      child: stepOne ? _buildStepTwo() : _buildStepOne(),
    );
  }

  Widget _buildStepOne() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        AppTextField(
          label: 'Registered email',
          hint: 'you@example.com',
          controller: _emailController,
          prefixIcon: Icons.mail_outline_rounded,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.done,
          onChanged: (_) {
            if (_errorText != null) setState(() => _errorText = null);
          },
        ),
        const SizedBox(height: 10),
        Text(
          'For your security, the response is the same whether or not the email is registered.',
          style: AppTypography.bodySmall.copyWith(height: 1.45),
        ),
        if (_errorText != null) ...<Widget>[
          const SizedBox(height: 14),
          InlineError(message: _errorText!),
        ],
        const SizedBox(height: 20),
        AppButton(
          label: 'Send code',
          expand: true,
          isLoading: _loading,
          onPressed: _loading ? null : _sendCode,
        ),
      ],
    );
  }

  Widget _buildStepTwo() {
    final String password = _passwordController.text;
    final String confirm = _confirmController.text;
    final String? confirmError = (confirm.isNotEmpty && confirm != password)
        ? 'Passwords do not match.'
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        AppCard(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: <Widget>[
              const Icon(
                Icons.mark_email_read_outlined,
                size: 20,
                color: AppColors.olive,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  context.read<AppSession>().demoMode
                      ? 'Demo preview: use code 123456. Codes expire after 15 minutes.'
                      : 'Enter the code from your email. Codes expire after 15 minutes.',
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        AppTextField(
          label: 'Email verification code',
          hint: 'Enter the code from your email',
          controller: _codeController,
          prefixIcon: Icons.pin_outlined,
          keyboardType: TextInputType.number,
          maxLength: 10,
          textInputAction: TextInputAction.next,
          onChanged: (_) {
            if (_errorText != null) setState(() => _errorText = null);
          },
        ),
        const SizedBox(height: 12),
        AppTextField(
          label: 'New password',
          hint: 'Create a strong password',
          controller: _passwordController,
          obscureText: true,
          prefixIcon: Icons.lock_outline_rounded,
          textInputAction: TextInputAction.next,
          onChanged: (String value) {
            setState(() {
              _rules = PasswordRules.evaluate(value, _emailController.text);
              if (_errorText != null) _errorText = null;
            });
          },
        ),
        const SizedBox(height: 12),
        PasswordChecklist(rules: _rules),
        const SizedBox(height: 16),
        AppTextField(
          label: 'Confirm new password',
          hint: 'Re-enter your new password',
          controller: _confirmController,
          obscureText: true,
          prefixIcon: Icons.lock_outline_rounded,
          textInputAction: TextInputAction.done,
          errorText: confirmError,
          onChanged: (_) {
            if (_errorText != null) setState(() => _errorText = null);
          },
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: _loading
                ? null
                : () {
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        const SnackBar(
                          content: Text(
                            'A new code was sent (demo code: 123456).',
                          ),
                        ),
                      );
                  },
            style: TextButton.styleFrom(
              foregroundColor: AppColors.olive,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              minimumSize: const Size(0, 36),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: const Text(
              'Resend code',
              style: TextStyle(
                fontFamily: AppTypography.family,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        if (_errorText != null) ...<Widget>[
          const SizedBox(height: 4),
          InlineError(message: _errorText!),
        ],
        const SizedBox(height: 12),
        AppButton(
          label: 'Reset password',
          expand: true,
          isLoading: _loading,
          onPressed: _loading ? null : _resetPassword,
        ),
        const SizedBox(height: 8),
        Center(
          child: Text(
            'After resetting, all active sessions are signed out.',
            textAlign: TextAlign.center,
            style: AppTypography.bodySmall,
          ),
        ),
      ],
    );
  }
}
