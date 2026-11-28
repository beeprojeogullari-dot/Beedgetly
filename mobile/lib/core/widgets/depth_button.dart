import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Pill or circle button with a darker lower lip, using the active theme.
class DepthButton extends StatelessWidget {
  const DepthButton({
    super.key,
    this.label,
    this.icon,
    this.onPressed,
    this.selected = true,
    this.loading = false,
    this.expand = false,
    this.circular = false,
    this.semanticLabel,
  });

  final String? label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool selected;
  final bool loading;
  final bool expand;
  final bool circular;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final enabled = onPressed != null && !loading;
    final face = !enabled
        ? colors.surfaceAlt
        : selected
            ? colors.primary
            : colors.surface;
    final lip = _lip(face);
    final foreground = selected && enabled ? colors.onPrimary : colors.textPrimary;
    final textStyle = Theme.of(context).textTheme.bodyLarge?.copyWith(
          color: foreground,
          fontWeight: FontWeight.w600,
        );
    final radius = BorderRadius.circular(28);
    final lipOutline = Border.all(color: colors.accentOutline, width: 1.5);
    final faceOutline = Border.all(
      color: colors.onPrimary == const Color(0xFFFFFFFF) ? colors.accentOutline : colors.onPrimary,
      width: selected ? 2 : 1,
    );

    final faceChild = loading
        ? Center(
            child: SizedBox.square(
              dimension: 22,
              child: CircularProgressIndicator(strokeWidth: 2.5, color: foreground),
            ),
          )
        : IconTheme(
            data: IconThemeData(color: foreground, size: circular ? 30 : 22),
            child: DefaultTextStyle(
              style: textStyle ?? TextStyle(color: foreground),
              child: Row(
                mainAxisSize: expand || circular ? MainAxisSize.max : MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) Icon(icon),
                  if (icon != null && label != null) const SizedBox(width: 8),
                  if (label != null && expand)
                    Flexible(child: Text(label!, textAlign: TextAlign.center, maxLines: 2)),
                  if (label != null && !expand) Text(label!, textAlign: TextAlign.center),
                ],
              ),
            ),
          );

    final button = circular
        ? SizedBox(
            width: 64,
            height: 70,
            child: DecoratedBox(
              decoration: BoxDecoration(color: lip, shape: BoxShape.circle, border: lipOutline),
              child: Padding(
                padding: const EdgeInsets.only(bottom: 7),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: face,
                    shape: BoxShape.circle,
                    border: faceOutline,
                  ),
                  child: faceChild,
                ),
              ),
            ),
          )
        : ConstrainedBox(
            constraints: BoxConstraints(minWidth: expand ? 0 : 48, minHeight: 48),
            child: SizedBox(
              width: expand ? double.infinity : null,
              child: DecoratedBox(
                decoration: BoxDecoration(color: lip, borderRadius: radius, border: lipOutline),
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 7),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: face,
                      borderRadius: radius,
                      border: faceOutline,
                    ),
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: label == null ? 12 : 18, vertical: 10),
                      child: faceChild,
                    ),
                  ),
                ),
              ),
            ),
          );

    return Semantics(
      button: true,
      enabled: enabled,
      label: semanticLabel ?? label,
      child: ExcludeSemantics(
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: enabled ? onPressed : null,
            customBorder: circular ? const CircleBorder() : RoundedRectangleBorder(borderRadius: radius),
            child: button,
          ),
        ),
      ),
    );
  }
}

Color _lip(Color face) {
  final hsl = HSLColor.fromColor(face);
  return hsl.withLightness((hsl.lightness - 0.34).clamp(0.0, 1.0)).toColor();
}
