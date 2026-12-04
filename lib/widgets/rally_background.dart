import 'package:flutter/material.dart';

/// Shared RALLY gradient background used across the app's screens.
class RallyBackground extends StatelessWidget {
  final Widget child;

  const RallyBackground({
    super.key,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          'lib/assets/images/rally_background.png',
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) {
            return const ColoredBox(color: Color(0xFF17143D));
          },
        ),
        child,
      ],
    );
  }
}
