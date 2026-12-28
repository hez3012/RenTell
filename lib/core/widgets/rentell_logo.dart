import 'package:flutter/material.dart';

/// Optimized RenTell logo (WebP assets, derived from the 1254px source).
class RentellLogo extends StatelessWidget {
  const RentellLogo({super.key, this.size = 96, this.small = false});

  final double size;
  final bool small;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'RenTell logo',
      image: true,
      child: Image.asset(
        small
            ? 'assets/images/branding/rentell_logo_small.webp'
            : 'assets/images/branding/rentell_logo.webp',
        width: size,
        height: size,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
      ),
    );
  }
}
