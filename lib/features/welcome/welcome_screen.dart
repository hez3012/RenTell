import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app/state/app_session.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/brand_hero.dart';
import '../../core/widgets/rentell_logo.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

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
                    'GET STARTED AS',
                    style: TextStyle(
                      fontFamily: AppTypography.family,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.5,
                      color: AppColors.limeSoft.withValues(alpha: 0.9),
                    ),
                  ),
                  const SizedBox(height: 12),
                  RoleOptionCard(
                    title: 'Owner',
                    subtitle: 'Manage properties, rooms, payments, and tenant records.',
                    icon: Icons.home_work_outlined,
                    onTap: () => context.push('/register/owner'),
                  ),
                  const SizedBox(height: 12),
                  RoleOptionCard(
                    title: 'Tenant',
                    subtitle: 'View your shared ledger, report concerns, and acknowledge room conditions.',
                    icon: Icons.meeting_room_outlined,
                    onTap: () => context.push('/register/tenant'),
                  ),
                  const SizedBox(height: 20),
                  Center(
                    child: Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        Text(
                          'Already have an account?',
                          style: TextStyle(
                            fontFamily: AppTypography.family,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                            color: AppColors.limeCream.withValues(alpha: 0.72),
                          ),
                        ),
                        TextButton(
                          onPressed: () => context.push('/login'),
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.limeNeon,
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            minimumSize: const Size(0, 36),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: const Text(
                            'Log in',
                            style: TextStyle(
                              fontFamily: AppTypography.family,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Center(
                    child: Text(
                      context.read<AppSession>().demoMode
                          ? 'Mock preview - real Google sign-in connects in the backend phase.'
                          : 'Secure sign-in with Google and your RenTell password.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: AppTypography.family,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: AppColors.limeCream.withValues(alpha: 0.5),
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

class RoleOptionCard extends StatelessWidget {
  const RoleOptionCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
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
