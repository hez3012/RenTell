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
import '../../data/models/user_profile.dart';
import '../../data/repositories/auth_repository.dart';
import 'widgets/auth_scaffold.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _loading = false;
  String? _errorText;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final String? emailError = Validators.email(_emailController.text);
    if (emailError != null) {
      setState(() => _errorText = emailError);
      return;
    }
    if (_passwordController.text.isEmpty) {
      setState(() => _errorText = 'Enter your RenTell password.');
      return;
    }
    setState(() {
      _loading = true;
      _errorText = null;
    });
    try {
      await context.read<AppSession>().login(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorText = error is AuthException
            ? error.message
            : 'Unable to log in. Please try again.';
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _demo(AppRole role) async {
    setState(() => _errorText = null);
    try {
      await context.read<AppSession>().signInDemo(role);
    } catch (_) {
      if (!mounted) return;
      setState(() => _errorText = 'Could not open the demo account.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool busy = _loading;
    return AuthScaffold(
      showLogo: true,
      title: 'Welcome back',
      subtitle: 'Log in with your registered email and RenTell password.',
      onBack: () => context.canPop() ? context.pop() : context.go('/welcome'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          AppTextField(
            label: 'Email address',
            hint: 'you@example.com',
            controller: _emailController,
            prefixIcon: Icons.mail_outline_rounded,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            onChanged: (_) {
              if (_errorText != null) setState(() => _errorText = null);
            },
          ),
          const SizedBox(height: 16),
          AppTextField(
            label: 'Password',
            hint: 'Your RenTell password',
            controller: _passwordController,
            obscureText: true,
            prefixIcon: Icons.lock_outline_rounded,
            textInputAction: TextInputAction.done,
            onChanged: (_) {
              if (_errorText != null) setState(() => _errorText = null);
            },
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: _loading
                  ? null
                  : () => context.push('/forgot-password'),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.olive,
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                minimumSize: const Size(0, 36),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const Text(
                'Forgot password?',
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
            const SizedBox(height: 12),
          ] else
            const SizedBox(height: 8),
          AppButton(
            label: 'Log in',
            expand: true,
            isLoading: _loading,
            onPressed: _loading ? null : _submit,
          ),
          if (context.read<AppSession>().demoMode) ...[
            const SizedBox(height: 24),
            Row(
              children: <Widget>[
                const Expanded(child: Divider()),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    'DEMO QUICK ACCESS',
                    style: TextStyle(
                      fontFamily: AppTypography.family,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.1,
                      color: AppColors.textSecondary.withValues(alpha: 0.9),
                    ),
                  ),
                ),
                const Expanded(child: Divider()),
              ],
            ),
            const SizedBox(height: 14),
            AppCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Mock accounts for this preview',
                    style: AppTypography.title.copyWith(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Owner: nena.reyes@gmail.com\n'
                    'Tenant: mika.santos@gmail.com\n'
                    'Password: Rentell123!',
                    style: AppTypography.bodySmall.copyWith(height: 1.5),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: AppButton(
                          label: 'Owner demo',
                          variant: AppButtonVariant.secondary,
                          onPressed: busy || _loading
                              ? null
                              : () => _demo(AppRole.owner),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: AppButton(
                          label: 'Tenant demo',
                          variant: AppButtonVariant.secondary,
                          onPressed: busy || _loading
                              ? null
                              : () => _demo(AppRole.tenant),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 18),
          Center(
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                Text('New to RenTell?', style: AppTypography.bodySmall),
                TextButton(
                  onPressed: _loading ? null : () => context.go('/welcome'),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.olive,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    minimumSize: const Size(0, 36),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text(
                    'Create an account',
                    style: TextStyle(
                      fontFamily: AppTypography.family,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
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
