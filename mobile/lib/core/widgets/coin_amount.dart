import 'package:flutter/material.dart';

/// Honeycomb mark plus the amount. The word "coin" is not shown.
class CoinAmount extends StatelessWidget {
  const CoinAmount(
    this.amount, {
    super.key,
    this.style,
    this.iconSize = 25,
    this.signed = false,
  });

  final int amount;
  final TextStyle? style;
  final double iconSize;
  final bool signed;

  @override
  Widget build(BuildContext context) {
    final label = signed && amount > 0 ? '+$amount' : '$amount';
    final base = style ?? DefaultTextStyle.of(context).style;
    return Semantics(
      label: label,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerRight,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(
              label,
              style: base.copyWith(
                fontSize: iconSize * 0.62,
                height: 1,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            SizedBox(width: iconSize * 0.28),
            Image.asset(
              'assets/brand/coin.png',
              width: iconSize,
              height: iconSize,
              filterQuality: FilterQuality.medium,
              excludeFromSemantics: true,
              errorBuilder: (context, error, stackTrace) => Icon(Icons.hexagon_outlined, size: iconSize),
            ),
          ],
        ),
      ),
    );
  }
}
