import 'package:flutter/material.dart';

/// The Soundify logo (rounded-square app icon) from `assets/logo`.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 72});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/logo/logo_512.png',
      width: size,
      height: size,
      // Decode at display size, not 512 px.
      cacheWidth: (size * MediaQuery.devicePixelRatioOf(context)).round(),
      semanticLabel: 'ساندیفای',
    );
  }
}
