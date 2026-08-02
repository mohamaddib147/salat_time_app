import 'package:flutter/material.dart';

/// Wraps [child] with the app's signature background: current theme surface
/// underneath, the Stitch-exported geometric star-pattern tile repeated on
/// top at low opacity for texture (see DESIGN.md: "Low-opacity (5%) arabesque
/// tessellations ... as a background fill"). Use this instead of a plain
/// Scaffold body / Container background anywhere in the app.
class AppBackground extends StatelessWidget {
  final Widget child;
  final double opacity;

  const AppBackground({
    super.key,
    required this.child,
    this.opacity = 0.05,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: Theme.of(context).scaffoldBackgroundColor),
        Positioned.fill(
          child: IgnorePointer(
            child: Opacity(
              opacity: opacity,
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  image: DecorationImage(
                    image: AssetImage('assets/images/star_pattern.png'),
                    repeat: ImageRepeat.repeat,
                  ),
                ),
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}
