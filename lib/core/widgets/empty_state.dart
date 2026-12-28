import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import 'rentell_logo.dart';

/// Friendly empty/placeholder state with optional action.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.title,
    required this.message,
    this.icon,
    this.action,
  });

  final String title;
  final String message;
  final IconData? icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (icon != null)
              Container(
                width: 64,
                height: 64,
                decoration: const BoxDecoration(
                  color: AppColors.limeCream,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 30, color: AppColors.forestDeep),
              )
            else
              const RentellLogo(size: 72, small: true),
            const SizedBox(height: 16),
            Text(title, textAlign: TextAlign.center, style: AppTypography.h2),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppTypography.body.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            if (action != null) ...<Widget>[
              const SizedBox(height: 18),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}
