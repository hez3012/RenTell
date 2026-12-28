import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app/state/app_session.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/info_row.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../data/models/tenant_enrollment.dart';
import '../../auth/widgets/auth_scaffold.dart';

class TenantEnrollmentStatusScreen extends StatelessWidget {
  const TenantEnrollmentStatusScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final AppSession session = context.watch<AppSession>();
    final TenantEnrollmentInfo? enrollment = session.enrollment;
    if (enrollment == null) return const SizedBox.shrink();

    final bool pending = enrollment.status == TenantEnrollmentStatus.pending;

    return AuthScaffold(
      showLogo: true,
      title: pending
          ? 'Waiting for Owner verification'
          : 'Enrollment not approved',
      subtitle: pending
          ? 'Your enrollment request was submitted. You’ll get access once the Owner accepts it.'
          : 'The Owner declined this request. You can try a new invitation code from the Owner.',
      trailing: TextButton(
        onPressed: () => session.signOut(),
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
          StatusPill(
            label: pending ? 'Pending Review' : 'Rejected',
            tone: pending ? StatusTone.warning : StatusTone.danger,
            icon: pending ? Icons.hourglass_top_rounded : Icons.cancel_outlined,
          ),
          const SizedBox(height: 16),
          AppCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: <Widget>[
                InfoRow(
                  icon: Icons.apartment_rounded,
                  label: 'Property',
                  value: enrollment.propertyName,
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Divider(height: 1),
                ),
                InfoRow(
                  icon: Icons.meeting_room_outlined,
                  label: 'Room',
                  value: enrollment.roomLabel,
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Divider(height: 1),
                ),
                InfoRow(
                  icon: Icons.groups_outlined,
                  label: 'Occupancy group',
                  value: enrollment.groupName,
                ),
                if (enrollment.message != null &&
                    enrollment.message!.isNotEmpty) ...<Widget>[
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Divider(height: 1),
                  ),
                  InfoRow(
                    icon: Icons.chat_bubble_outline_rounded,
                    label: 'Your message to the Owner',
                    value: enrollment.message!,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (pending)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.surfaceVariant,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Icon(
                    Icons.schedule_rounded,
                    size: 19,
                    color: AppColors.olive,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Keep the app installed. When the Owner accepts your request in RenTell, your Tenant dashboard becomes available on your next login.',
                      style: AppTypography.bodySmall.copyWith(height: 1.45),
                    ),
                  ),
                ],
              ),
            )
          else
            AppButton(
              label: 'Enter a new code',
              icon: Icons.key_rounded,
              expand: true,
              onPressed: () {
                session.clearInvitationPreview();
                context.go('/tenant/join');
              },
            ),
          const SizedBox(height: 16),
          AppButton(
            label: 'Sign out',
            icon: Icons.logout_rounded,
            variant: AppButtonVariant.secondary,
            expand: true,
            onPressed: () => session.signOut(),
          ),
          const SizedBox(height: 14),
          Center(
            child: Text(
              'Demo note: Owner approval will be handled by the backend once Supabase is connected.',
              textAlign: TextAlign.center,
              style: AppTypography.bodySmall.copyWith(height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}
