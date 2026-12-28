import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Dark Cyber Lime gradient container for splash/auth/dashboard hero areas.
class BrandHero extends StatelessWidget {
  const BrandHero({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.borderRadius,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: AppColors.heroGradient,
        borderRadius: borderRadius,
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}
