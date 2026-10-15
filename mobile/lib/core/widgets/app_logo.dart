import 'package:flutter/material.dart';

class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.height = 160});

  final double height;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/brand/logo.png',
      height: height,
      fit: BoxFit.contain,
      semanticLabel: 'Beedgetly',
      errorBuilder: (context, error, stackTrace) => Icon(Icons.hexagon_outlined, size: height * 0.6),
    );
  }
}
