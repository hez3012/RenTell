import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app/state/app_session.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../data/models/user_profile.dart';
import '../../data/repositories/auth_repository.dart';
import 'widgets/auth_scaffold.dart';

class RegisterRoleScreen extends StatefulWidget {
  const RegisterRoleScreen({super.key, required this.role});

  final AppRole role;

  @override
  State<RegisterRoleScreen> createState() => _RegisterRoleScreenState();
}

class _RegisterRoleScreenState extends State<RegisterRoleScreen> {
  bool _waitingForGoogle = false;
  bool _navigated = false;
  String? _errorText;

  Future<void> _continueWithGoogle(BuildContext context) async {
    final AppSession session = context.read<AppSession>();
    if (!session.demoMode) {
      setState(() {
        _waitingForGoogle = true;
        _errorText = null;
      });
      try {
        await session.startGoogleOAuth(widget.role);
      } catch (error) {
        if (!mounted) return;
        setState(() {
          _waitingForGoogle = false;
          _errorText = error is AuthException
              ? error.message
              : 'Could not start Google sign-in. Please try again.';
        });
      }
      return;
    }
    final String email = session.mockEmailForRole(widget.role);
    final bool? confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext sheetContext) =>
          _MockGoogleSheet(email: email, role: widget.role),
    );
    if (confirmed == true && context.mounted) {
      session.startRegistration(widget.role);
      context.push('/register/password');
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppRole role = widget.role;
    final bool isOwner = role == AppRole.owner;
    final AppSession session = context.watch<AppSession>();
    final bool liveMode = !session.demoMode;
    if (liveMode &&
        _waitingForGoogle &&
        session.draftRole == role &&
        session.draftEmail != null &&
        !_navigated) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _navigated) return;
        _navigated = true;
        _waitingForGoogle = false;
        context.push('/register/password');
      });
    }

    return AuthScaffold(
      onBack: () => context.canPop() ? context.pop() : context.go('/welcome'),
      title: isOwner ? 'Create an Owner account' : 'Create a Tenant account',
      subtitle: isOwner
          ? 'New owners don’t need an invitation or approval. Start with Google, then create your RenTell password.'
          : 'Register with Google first. After that you’ll enter the invitation code from your boarding house Owner.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          AppCard(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: <Widget>[
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: AppColors.limeNeon,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(
                    isOwner
                        ? Icons.home_work_outlined
                        : Icons.meeting_room_outlined,
                    color: AppColors.cyberInk,
                    size: 25,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        isOwner ? 'Owner' : 'Tenant',
                        style: AppTypography.title.copyWith(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isOwner
                            ? 'One permanent role per account'
                            : 'Join a household with an Owner-issued code',
                        style: AppTypography.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          AppButton(
            label: 'Continue with Google',
            icon: Icons.g_mobiledata_rounded,
            expand: true,
            isLoading: liveMode && _waitingForGoogle,
            onPressed: liveMode && _waitingForGoogle
                ? null
                : () => _continueWithGoogle(context),
          ),
          const SizedBox(height: 10),
          if (liveMode) ...<Widget>[
            Text(
              _waitingForGoogle
                  ? 'Complete Google sign-in in the browser, then return here. This continues automatically.'
                  : 'You will be taken to Google in your browser to choose your account.',
              style: AppTypography.bodySmall.copyWith(height: 1.45),
            ),
            if (_errorText != null) ...<Widget>[
              const SizedBox(height: 10),
              InlineError(message: _errorText!),
            ],
          ] else ...<Widget>[
            Text(
              'Mock Google account for this preview: ${session.mockEmailForRole(role)}',
              style: AppTypography.bodySmall,
            ),
          ],
          const SizedBox(height: 24),
          Center(
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                Text(
                  'Already have an account?',
                  style: AppTypography.bodySmall,
                ),
                TextButton(
                  onPressed: () => context.go('/login'),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.olive,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    minimumSize: const Size(0, 36),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text(
                    'Log in',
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
          if (!liveMode) ...<Widget>[
            const SizedBox(height: 18),
            Text(
              'Mock preview mode — real Google sign-in runs through the Supabase OAuth browser flow.',
              style: AppTypography.bodySmall.copyWith(height: 1.45),
            ),
          ],
        ],
      ),
    );
  }
}

class _MockGoogleSheet extends StatefulWidget {
  const _MockGoogleSheet({required this.email, required this.role});

  final String email;
  final AppRole role;

  @override
  State<_MockGoogleSheet> createState() => _MockGoogleSheetState();
}

class _MockGoogleSheetState extends State<_MockGoogleSheet> {
  bool _loading = false;

  Future<void> _continue() async {
    setState(() => _loading = true);
    await Future<void>.delayed(const Duration(milliseconds: 500));
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final String initial = widget.email.isEmpty
        ? 'G'
        : widget.email[0].toUpperCase();
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 12, 22, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Center(
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.outline,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: <Widget>[
                Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.outline),
                  ),
                  child: const Text(
                    'G',
                    style: TextStyle(
                      fontFamily: AppTypography.family,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF4285F4),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  'Sign in with Google',
                  style: AppTypography.h2.copyWith(fontSize: 18),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Choose an account to continue to RenTell.',
              style: AppTypography.bodySmall,
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.surfaceVariant,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.outline),
              ),
              child: Row(
                children: <Widget>[
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: AppColors.limeSoft,
                    child: Text(
                      initial,
                      style: const TextStyle(
                        fontFamily: AppTypography.family,
                        fontWeight: FontWeight.w800,
                        color: AppColors.cyberInk,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          widget.email,
                          style: const TextStyle(
                            fontFamily: AppTypography.family,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Mock Google account · ${widget.role.label}',
                          style: AppTypography.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.check_circle_rounded,
                    color: AppColors.olive,
                    size: 20,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            AppButton(
              label: 'Continue',
              expand: true,
              isLoading: _loading,
              onPressed: _loading ? null : _continue,
            ),
            const SizedBox(height: 8),
            Center(
              child: TextButton(
                onPressed: _loading
                    ? null
                    : () => Navigator.of(context).pop(false),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.textSecondary,
                ),
                child: const Text('Cancel'),
              ),
            ),
            Center(
              child: Text(
                'Demo only — real Google OAuth is connected in the backend phase.',
                textAlign: TextAlign.center,
                style: AppTypography.bodySmall,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
