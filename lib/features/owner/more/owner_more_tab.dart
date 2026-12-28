import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app/state/app_session.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_tab_header.dart';
import '../../../core/widgets/more_tile.dart';
import '../../../core/widgets/notification_bell.dart';
import '../../../core/widgets/section_header.dart';
import '../../../data/models/user_profile.dart';

class OwnerMoreTab extends StatelessWidget {
  const OwnerMoreTab({
    super.key,
    required this.profile,
    required this.unreadCount,
    required this.onBell,
  });

  final UserProfile profile;
  final int unreadCount;
  final VoidCallback onBell;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Column(
        children: <Widget>[
          AppTabHeader(
            title: 'More',
            subtitle: 'Reports, archives, and account',
            trailing: NotificationBell(unreadCount: unreadCount, onTap: onBell),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
              children: <Widget>[
                AppCard(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: <Widget>[
                      CircleAvatar(
                        radius: 26,
                        backgroundColor: AppColors.limeSoft,
                        child: Text(
                          profile.initials,
                          style: const TextStyle(
                            fontFamily: AppTypography.family,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: AppColors.cyberInk,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              profile.displayName,
                              style: AppTypography.title.copyWith(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(profile.email, style: AppTypography.bodySmall),
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.limeCream,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: const Text(
                                'Owner',
                                style: TextStyle(
                                  fontFamily: AppTypography.family,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.forestDeep,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SectionHeader(title: 'Manage', topPadding: 16),
                AppCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: <Widget>[
                      MoreTile(
                        icon: Icons.report_problem_outlined,
                        title: 'Incidents',
                        subtitle: 'Reports across your groups',
                        onTap: () => context.push('/owner/incidents'),
                      ),
                      const Divider(height: 1),
                      MoreTile(
                        icon: Icons.door_front_door_outlined,
                        title: 'Move-out requests',
                        subtitle: 'Review, approve, or cancel departures',
                        onTap: () => context.push('/owner/move-out-requests'),
                      ),
                      const Divider(height: 1),
                      MoreTile(
                        icon: Icons.fact_check_outlined,
                        title: 'Room conditions',
                        subtitle: 'Initial records and acknowledgments',
                        onTap: () => context.push('/owner/room-conditions'),
                      ),
                      const Divider(height: 1),
                      MoreTile(
                        icon: Icons.inventory_2_outlined,
                        title: 'Closed groups & receivables',
                        subtitle: 'Historical balances and records',
                        onTap: () => context.push('/owner/receivables'),
                      ),
                      const Divider(height: 1),
                      MoreTile(
                        icon: Icons.notifications_none_rounded,
                        title: 'Notifications',
                        subtitle: 'Reminders and updates',
                        onTap: onBell,
                      ),
                    ],
                  ),
                ),
                const SectionHeader(title: 'Account', topPadding: 8),
                AppCard(
                  padding: EdgeInsets.zero,
                  child: MoreTile(
                    icon: Icons.manage_accounts_outlined,
                    title: 'Profile & settings',
                    subtitle: 'Name, contact, password, account deletion',
                    onTap: () => context.push('/profile'),
                  ),
                ),
                const SizedBox(height: 20),
                AppButton(
                  label: 'Sign out',
                  icon: Icons.logout_rounded,
                  variant: AppButtonVariant.secondary,
                  expand: true,
                  onPressed: () => context.read<AppSession>().signOut(),
                ),
                const SizedBox(height: 16),
                const Center(
                  child: Text(
                    'RenTell v1.0.0 · Cyber Lime',
                    style: TextStyle(
                      fontFamily: AppTypography.family,
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textSecondary,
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
