import 'package:flutter/material.dart';

/// The Stitch-exported Kaaba silhouette (verified genuinely transparent PNG).
/// Used sparingly as a decorative accent evoking the qibla/direction-of-prayer
/// theme - never as a literal navigational element.
class KaabaMotif extends StatelessWidget {
  final double size;
  final double opacity;

  const KaabaMotif({super.key, this.size = 64, this.opacity = 1});

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: opacity,
      child: Image.asset(
        'assets/images/kaaba_motif.png',
        width: size,
        height: size,
        fit: BoxFit.contain,
      ),
    );
  }
}
