import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Dark surface with a soft primary glow, matching the dashboard card style.
class GlowCard extends StatelessWidget {
  const GlowCard({super.key, required this.child, this.padding});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: colors.border),
      ),
      child: Stack(
        children: [
          Positioned(
            top: -90,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                width: 240,
                height: 180,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: colors.primary.withValues(alpha: 0.16),
                      blurRadius: 70,
                      spreadRadius: 24,
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: padding ?? const EdgeInsets.fromLTRB(20, 20, 20, 18),
            child: child,
          ),
        ],
      ),
    );
  }
}
