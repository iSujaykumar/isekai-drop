import 'package:flutter/material.dart';

import 'design_tokens.dart';

/// Clean, solid obsidian (dark) or neutral (light) page background.
/// No neon gradients or glow blobs.
class PortalGlow extends StatelessWidget {
  const PortalGlow({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ColoredBox(
      color: dark ? IdColors.darkBackground : IdColors.lightBackground,
      child: const SizedBox.expand(),
    );
  }
}
