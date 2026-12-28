import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

enum StatusTone { success, warning, danger, info, neutral, missing }

/// Semantic status pill used for payments, incidents, move-out statuses, etc.
class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.label,
    required this.tone,
    this.icon,
  });

  final String label;
  final StatusTone tone;
  final IconData? icon;

  Color get _background {
    switch (tone) {
      case StatusTone.success:
        return AppColors.successBg;
      case StatusTone.warning:
        return AppColors.warningBg;
      case StatusTone.danger:
        return AppColors.dangerBg;
      case StatusTone.info:
        return AppColors.infoBg;
      case StatusTone.neutral:
        return AppColors.neutralBg;
      case StatusTone.missing:
        return AppColors.missingBg;
    }
  }

  Color get _foreground {
    switch (tone) {
      case StatusTone.success:
        return AppColors.successText;
      case StatusTone.warning:
        return AppColors.warningText;
      case StatusTone.danger:
        return AppColors.dangerText;
      case StatusTone.info:
        return AppColors.infoText;
      case StatusTone.neutral:
        return AppColors.neutralText;
      case StatusTone.missing:
        return AppColors.missingText;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: _background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: 13, color: _foreground),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontFamily: AppTypography.family,
              fontSize: 11.5,
              height: 1.1,
              fontWeight: FontWeight.w700,
              color: _foreground,
            ),
          ),
        ],
      ),
    );
  }
}
