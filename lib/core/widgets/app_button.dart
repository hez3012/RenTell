import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

enum AppButtonVariant { primary, secondary, danger, text }

/// Design-system button (Cyber Lime).
class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.isLoading = false,
    this.icon,
    this.expand = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final bool isLoading;
  final IconData? icon;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final bool enabled = onPressed != null && !isLoading;

    late final Color background;
    late final Color foreground;
    BorderSide? side;

    switch (variant) {
      case AppButtonVariant.primary:
        background = enabled ? AppColors.limeNeon : AppColors.disabledBg;
        foreground = enabled ? AppColors.cyberInk : AppColors.disabledText;
        break;
      case AppButtonVariant.secondary:
        background = enabled ? AppColors.surface : AppColors.disabledBg;
        foreground = enabled ? AppColors.forestDeep : AppColors.disabledText;
        side = BorderSide(
          color: enabled ? AppColors.outline : AppColors.disabledBg,
        );
        break;
      case AppButtonVariant.danger:
        background = enabled ? AppColors.dangerText : AppColors.disabledBg;
        foreground = enabled ? Colors.white : AppColors.disabledText;
        break;
      case AppButtonVariant.text:
        background = Colors.transparent;
        foreground = enabled ? AppColors.olive : AppColors.disabledText;
        break;
    }

    final double height = variant == AppButtonVariant.text ? 44 : 52;

    final Widget content = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        if (isLoading)
          SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              color: foreground,
            ),
          )
        else if (icon != null)
          Icon(icon, size: 19, color: foreground),
        if (isLoading || icon != null) const SizedBox(width: 10),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: AppTypography.family,
              fontSize: 15,
              height: 1.1,
              fontWeight: FontWeight.w700,
              color: foreground,
            ),
          ),
        ),
      ],
    );

    final Widget button = Material(
      color: background,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: enabled ? onPressed : null,
        child: Container(
          height: height,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          alignment: Alignment.center,
          decoration: side == null
              ? null
              : BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.fromBorderSide(side),
                ),
          child: content,
        ),
      ),
    );

    return expand ? SizedBox(width: double.infinity, child: button) : button;
  }
}
