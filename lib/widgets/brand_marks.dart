import 'dart:math' as math;
import 'package:flutter/material.dart';

/// A simple, stylized dome + minaret silhouette, drawn in code.
///
/// Note: the Stitch export's `salat_time_logo/screen.png` turned out to be a
/// broken asset - it has the design tool's transparency-preview checkerboard
/// baked into its actual opaque pixels (verified: alpha=255 everywhere),
/// not real transparency, so it can't be used as-is. This is a from-scratch
/// substitute in the same spirit (mosque dome + minaret) rather than an
/// attempt to pixel-match the original illustration. Swap this out if a
/// properly-exported transparent PNG becomes available.
class MosqueSilhouette extends StatelessWidget {
  final double size;
  final Color color;

  const MosqueSilhouette({super.key, this.size = 48, required this.color});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _MosquePainter(color: color)),
    );
  }
}

class _MosquePainter extends CustomPainter {
  final Color color;
  const _MosquePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    final w = size.width;
    final h = size.height;

    // Base platform
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.06, h * 0.72, w * 0.88, h * 0.09),
        Radius.circular(h * 0.015),
      ),
      paint,
    );

    // Main dome + arch body
    final domeRect = Rect.fromLTWH(w * 0.14, h * 0.18, w * 0.52, h * 0.52);
    final domePath = Path()
      ..moveTo(w * 0.14, h * 0.72)
      ..lineTo(w * 0.14, h * 0.5)
      ..arcTo(domeRect, math.pi, math.pi, false)
      ..lineTo(w * 0.66, h * 0.72)
      ..close();
    canvas.drawPath(domePath, paint);

    // Doorway cut-out (pointed arch)
    final doorPaint = Paint()..blendMode = BlendMode.clear;
    final doorRect = Rect.fromLTWH(w * 0.32, h * 0.5, w * 0.2, h * 0.22);
    final doorPath = Path()
      ..moveTo(w * 0.32, h * 0.72)
      ..lineTo(w * 0.32, h * 0.58)
      ..arcTo(doorRect.translate(0, -h * 0.06), math.pi, math.pi, false)
      ..lineTo(w * 0.52, h * 0.72)
      ..close();
    canvas.saveLayer(Rect.fromLTWH(0, 0, w, h), Paint());
    canvas.drawPath(domePath, paint);
    canvas.drawPath(doorPath, doorPaint);
    canvas.restore();

    // Small dome finial
    canvas.drawCircle(Offset(w * 0.4, h * 0.16), w * 0.025, paint);

    // Minaret tower
    canvas.drawRect(Rect.fromLTWH(w * 0.74, h * 0.3, w * 0.09, h * 0.42), paint);
    // Minaret cap
    final capPath = Path()
      ..moveTo(w * 0.72, h * 0.3)
      ..lineTo(w * 0.785, h * 0.14)
      ..lineTo(w * 0.85, h * 0.3)
      ..close();
    canvas.drawPath(capPath, paint);
    // Minaret spire
    canvas.drawCircle(Offset(w * 0.785, h * 0.1), w * 0.018, paint);
  }

  @override
  bool shouldRepaint(covariant _MosquePainter oldDelegate) => oldDelegate.color != color;
}

/// Small rounded-square app icon / wordmark badge used in the shared header
/// and splash screen. Uses the real logo artwork (assets/images/logo.png).
///
/// The logo's green+gold strokes are fixed colors baked into the image (not
/// theme-tintable), so it's always placed on a stable light backing chip -
/// in both light AND dark mode - rather than a theme-colored one. Without
/// this, the logo's green linework would nearly disappear against the dark
/// theme's near-black-green backgrounds.
class AppLogoMark extends StatelessWidget {
  final double size;

  const AppLogoMark({super.key, this.size = 32});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.14),
      decoration: BoxDecoration(
        color: const Color(0xFFF9F9F8),
        borderRadius: BorderRadius.circular(size * 0.28),
      ),
      child: Image.asset('assets/images/logo.png', fit: BoxFit.contain),
    );
  }
}
