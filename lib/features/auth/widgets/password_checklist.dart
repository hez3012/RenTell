import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/validators.dart';

class PasswordChecklist extends StatelessWidget {
  const PasswordChecklist({super.key, required this.rules});

  final PasswordRules rules;

  @override
  Widget build(BuildContext context) {
    final List<({String label, bool met})> items = <({String label, bool met})>[
      (label: 'At least 8 characters', met: rules.lengthOk),
      (label: 'One uppercase letter (A–Z)', met: rules.uppercase),
      (label: 'One lowercase letter (a–z)', met: rules.lowercase),
      (label: 'One number (0–9)', met: rules.number),
      (label: 'One symbol (e.g. ! # @)', met: rules.symbol),
      (label: 'Not the same as your email', met: rules.notEmail),
    ];

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surfaceVariant,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            'PASSWORD REQUIREMENTS',
            style: TextStyle(
              fontFamily: AppTypography.family,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.1,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 10),
          for (final ({String label, bool met}) item in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: <Widget>[
                  Icon(
                    item.met
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    size: 16,
                    color: item.met
                        ? AppColors.successText
                        : AppColors.disabledText,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      item.label,
                      style: TextStyle(
                        fontFamily: AppTypography.family,
                        fontSize: 12.5,
                        height: 1.2,
                        fontWeight: item.met
                            ? FontWeight.w600
                            : FontWeight.w500,
                        color: item.met
                            ? AppColors.textPrimary
                            : AppColors.textSecondary,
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
