import 'package:flutter/material.dart';

class BrandLogo extends StatelessWidget {
  const BrandLogo({
    this.height = 30,
    this.semanticLabel,
    this.showAppName = false,
    super.key,
  });

  final double height;
  final String? semanticLabel;
  final bool showAppName;

  @override
  Widget build(BuildContext context) {
    final logo = Image.asset(
      'ventas-express-logo/ventas-express-logo-light1.png',
      height: height,
      fit: BoxFit.contain,
      semanticLabel: semanticLabel,
      filterQuality: FilterQuality.high,
    );

    if (!showAppName) {
      return logo;
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        logo,
        const SizedBox(height: 6),
        Text(
          'Ventas Express',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: 0.3,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}
