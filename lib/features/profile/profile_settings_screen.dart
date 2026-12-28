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
import '../../core/widgets/section_header.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/models/user_profile.dart';
import '../auth/widgets/auth_scaffold.dart';

class ProfileSettingsScreen extends StatefulWidget {
  const ProfileSettingsScreen({super.key});

  @override
  State<ProfileSettingsScreen> createState() => _ProfileSettingsScreenState();
}

class _ProfileSettingsScreenState extends State<ProfileSettingsScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _contactController = TextEditingController();
  late final TextEditingController _emailController;

  bool _initialized = false;
  bool _saving = false;
  bool _nameTouched = false;
  bool _contactTouched = false;
  String? _errorText;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final profile = context.read<AppSession>().profile;
    if (profile != null) {
      _nameController.text = profile.displayName;
      _contactController.text = profile.contactNumber;
      _emailController = TextEditingController(text: profile.email);
    } else {
      _emailController = TextEditingController();
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _contactController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _nameTouched = true;
      _contactTouched = true;
      _errorText = null;
    });
    if (Validators.requiredText(_nameController.text) != null ||
        Validators.contactNumber(_contactController.text) != null) {
      return;
    }
    setState(() => _saving = true);
    try {
      await context.read<AppSession>().updateProfile(
        displayName: _nameController.text,
        contactNumber: _contactController.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Profile updated.')));
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorText = error is AuthException
            ? error.message
            : 'Could not update your profile. Please try again.';
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = context.watch<AppSession>().profile;
    if (profile == null) return const SizedBox.shrink();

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

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Profile & settings'),
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.pop(),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Center(
              child: Column(
                children: <Widget>[
                  CircleAvatar(
                    radius: 38,
                    backgroundColor: AppColors.limeSoft,
                    child: Text(
                      profile.initials,
                      style: const TextStyle(
                        fontFamily: AppTypography.family,
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: AppColors.cyberInk,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.limeCream,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${profile.role.label} account',
                      style: const TextStyle(
                        fontFamily: AppTypography.family,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppColors.forestDeep,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'One permanent role per account. Email changes require deleting the account and registering again.',
                    textAlign: TextAlign.center,
                    style: AppTypography.bodySmall.copyWith(height: 1.4),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            AppTextField(
              label: 'Display name',
              controller: _nameController,
              prefixIcon: Icons.badge_outlined,
              errorText: nameError,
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
              onChanged: (_) => setState(() {
                _contactTouched = true;
                _errorText = null;
              }),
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
            if (_errorText != null) ...<Widget>[
              const SizedBox(height: 12),
              InlineError(message: _errorText!),
            ],
            const SizedBox(height: 18),
            AppButton(
              label: 'Save changes',
              expand: true,
              isLoading: _saving,
              onPressed: valid && !_saving ? _save : null,
            ),
            const SectionHeader(title: 'Account'),
            AppCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Account deletion (Reset Everything)',
                    style: AppTypography.title.copyWith(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Owner deletion requires zero active and zero setup occupancy groups. Tenant deletion requires zero active memberships. Deletion also needs your current RenTell password, backend eligibility re-checks, and is wired when Supabase is connected.',
                    style: AppTypography.bodySmall.copyWith(height: 1.45),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            AppButton(
              label: 'Sign out',
              icon: Icons.logout_rounded,
              variant: AppButtonVariant.secondary,
              expand: true,
              onPressed: () => context.read<AppSession>().signOut(),
            ),
          ],
        ),
      ),
    );
  }
}
