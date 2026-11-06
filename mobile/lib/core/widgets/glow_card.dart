import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Dashboard panel. Same flat ink as a transaction card.
class GlowCard extends StatelessWidget {
  const GlowCard({super.key, required this.child, this.padding, this.radius = 24});

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final resolved = padding ?? const EdgeInsets.fromLTRB(20, 20, 20, 18);
    return Container(
      clipBehavior: Clip.antiAlias,
      padding: resolved,
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: context.colors.primary.withValues(alpha: 0.55)),
      ),
      child: child,
    );
  }
}
