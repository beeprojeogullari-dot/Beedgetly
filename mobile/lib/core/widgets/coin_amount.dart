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
    return Semantics(
      label: label,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(
            'assets/brand/coin.png',
            width: iconSize,
            height: iconSize,
            filterQuality: FilterQuality.medium,
            excludeFromSemantics: true,
            errorBuilder: (context, error, stackTrace) =>
                Icon(Icons.hexagon_outlined, size: iconSize),
          ),
          SizedBox(width: iconSize * 0.28),
          Text(label, style: style),
        ],
      ),
    );
  }
}
