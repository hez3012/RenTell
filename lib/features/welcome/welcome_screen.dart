import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../app/state/app_session.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/brand_hero.dart';
import '../../core/widgets/rentell_logo.dart';
import '../../data/models/user_profile.dart';

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  AppRole? _loadingRole;

  Future<void> _continueAs(AppRole role) async {
    if (_loadingRole != null) return;
    setState(() => _loadingRole = role);
    try {
      await context.read<AppSession>().signInDemo(role);
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingRole = null);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not start the demo. Try again.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: AppColors.cyberInk,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: AppColors.cyberInk,
        body: BrandHero(
          padding: EdgeInsets.zero,
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 22, 22, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const RentellLogo(size: 78),
                  const SizedBox(height: 30),
                  RichText(
                    text: const TextSpan(
                      style: TextStyle(
                        fontFamily: AppTypography.family,
                        fontSize: 31,
                        height: 1.16,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.6,
                        color: AppColors.limeCream,
                      ),
                      children: <TextSpan>[
                        TextSpan(text: 'Rent made clear.\n'),
                        TextSpan(
                          text: 'Records made simple.',
                          style: TextStyle(color: AppColors.limeNeon),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'One organized place for boarding house payments, '
                    'room conditions, and tenant concerns.',
                    style: TextStyle(
                      fontFamily: AppTypography.family,
                      fontSize: 14.5,
                      height: 1.5,
                      fontWeight: FontWeight.w400,
                      color: AppColors.limeCream.withValues(alpha: 0.76),
                    ),
                  ),
                  const SizedBox(height: 34),
                  Text(
                    'CONTINUE AS',
                    style: TextStyle(
                      fontFamily: AppTypography.family,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.5,
                      color: AppColors.limeSoft.withValues(alpha: 0.9),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _RoleOptionCard(
                    title: 'Owner',
                    subtitle: 'Manage properties, rooms, payments, and tenant records.',
                    icon: Icons.home_work_outlined,
                    isLoading: _loadingRole == AppRole.owner,
                    onTap: _loadingRole == null
                        ? () => _continueAs(AppRole.owner)
                        : null,
                  ),
                  const SizedBox(height: 12),
                  _RoleOptionCard(
                    title: 'Tenant',
                    subtitle: 'View your shared ledger, report concerns, and acknowledge room conditions.',
                    icon: Icons.meeting_room_outlined,
                    isLoading: _loadingRole == AppRole.tenant,
                    onTap: _loadingRole == null
                        ? () => _continueAs(AppRole.tenant)
                        : null,
                  ),
                  const SizedBox(height: 22),
                  Center(
                    child: Text(
                      'Demo preview — full sign-in and onboarding flows come next.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: AppTypography.family,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        color: AppColors.limeCream.withValues(alpha: 0.55),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RoleOptionCard extends StatelessWidget {
  const _RoleOptionCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.isLoading,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final bool isLoading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.06),
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: AppColors.limeSoft.withValues(alpha: 0.28),
            ),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppColors.limeNeon,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(icon, color: AppColors.cyberInk, size: 25),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      style: const TextStyle(
                        fontFamily: AppTypography.family,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: AppColors.limeCream,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontFamily: AppTypography.family,
                        fontSize: 12.5,
                        height: 1.4,
                        fontWeight: FontWeight.w400,
                        color: AppColors.limeCream.withValues(alpha: 0.72),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              if (isLoading)
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: AppColors.limeNeon,
                  ),
                )
              else
                const Icon(
                  Icons.arrow_forward_rounded,
                  color: AppColors.limeSoft,
                  size: 22,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
