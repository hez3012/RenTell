import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

/// Design-system dropdown field (label above, white rounded input).
class AppDropdownField<T> extends StatelessWidget {
  const AppDropdownField({
    super.key,
    required this.label,
    required this.items,
    required this.onChanged,
    this.value,
    this.hint,
    this.errorText,
    this.prefixIcon,
    this.enabled = true,
  });

  final String label;
  final T? value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?>? onChanged;
  final String? hint;
  final String? errorText;
  final IconData? prefixIcon;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final bool hasError = errorText != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: const TextStyle(
            fontFamily: AppTypography.family,
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          decoration: BoxDecoration(
            color: enabled ? AppColors.surface : AppColors.disabledBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: hasError ? AppColors.danger : AppColors.outline,
              width: hasError ? 1.4 : 1,
            ),
          ),
          child: Row(
            children: <Widget>[
              if (prefixIcon != null) ...<Widget>[
                Icon(
                  prefixIcon,
                  size: 20,
                  color: enabled ? AppColors.olive : AppColors.disabledText,
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<T>(
                    value: value,
                    isExpanded: true,
                    hint: Text(
                      hint ?? 'Select',
                      style: const TextStyle(
                        fontFamily: AppTypography.family,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w400,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    items: items,
                    onChanged: enabled ? onChanged : null,
                    dropdownColor: AppColors.surface,
                    borderRadius: BorderRadius.circular(12),
                    icon: const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: AppColors.textSecondary,
                    ),
                    style: TextStyle(
                      fontFamily: AppTypography.family,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w500,
                      color: enabled
                          ? AppColors.textPrimary
                          : AppColors.disabledText,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (hasError) ...<Widget>[
          const SizedBox(height: 4),
          Text(
            errorText!,
            style: const TextStyle(
              fontFamily: AppTypography.family,
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              color: AppColors.dangerText,
            ),
          ),
        ],
      ],
    );
  }
}
