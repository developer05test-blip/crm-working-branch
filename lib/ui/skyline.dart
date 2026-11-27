import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../flavor.dart';

class _Tower {
  const _Tower(this.x, this.w, this.h, this.layer);

  /// Left edge and width as a fraction of the canvas width, height as a fraction of its height.
  final double x, w, h;

  /// 0 = far (pale), 1 = middle, 2 = near.
  final int layer;
}

const _towers = [
  _Tower(0.00, 0.14, 0.62, 0),
  _Tower(0.12, 0.12, 0.80, 0),
  _Tower(0.30, 0.13, 0.56, 0),
  _Tower(0.46, 0.12, 0.88, 0),
  _Tower(0.62, 0.14, 0.60, 0),
  _Tower(0.80, 0.13, 0.74, 0),
  _Tower(0.05, 0.12, 0.46, 1),
  _Tower(0.20, 0.14, 0.60, 1),
  _Tower(0.38, 0.12, 0.40, 1),
  _Tower(0.52, 0.15, 0.56, 1),
  _Tower(0.72, 0.12, 0.48, 1),
  _Tower(0.86, 0.14, 0.62, 1),
  _Tower(-0.02, 0.16, 0.28, 2),
  _Tower(0.16, 0.13, 0.34, 2),
  _Tower(0.33, 0.17, 0.26, 2),
  _Tower(0.54, 0.13, 0.32, 2),
  _Tower(0.70, 0.17, 0.27, 2),
  _Tower(0.90, 0.13, 0.34, 2),
];

/// City skyline: towers grow up as [rise] goes 0 -> 1 and their windows twinkle with [glow]
/// (0 -> 1, looped). [dark] suits a deep blue background, otherwise a light one.
class SkylinePainter extends CustomPainter {
  const SkylinePainter({
    required this.rise,
    required this.glow,
    this.dark = true,
  });

  final double rise;
  final double glow;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final body = dark
        ? [
            Color.lerp(Colors.black, Flavor.primary, 0.75)!,
            Color.lerp(Colors.black, Flavor.primary, 0.5)!,
            Color.lerp(Colors.black, Flavor.primary, 0.3)!,
          ]
        : [
            Color.lerp(Colors.white, Flavor.primary, 0.35)!,
            Color.lerp(Colors.white, Flavor.primary, 0.65)!,
            Flavor.primary,
          ];
    final bodyAlpha = dark ? const [0.5, 0.8, 1.0] : const [0.55, 0.75, 1.0];
    final windowColor = dark ? const Color(0xFFFFD98A) : Colors.white;

    for (var i = 0; i < _towers.length; i++) {
      final t = _towers[i];
      // Each tower starts a little later than the previous one on its layer.
      final local = ((rise * 1.7) - (i % 6) * 0.07 - t.layer * 0.12).clamp(
        0.0,
        1.0,
      );
      final eased = Curves.easeOutCubic.transform(local);
      if (eased <= 0) continue;
      final w = t.w * size.width;
      final h = t.h * size.height * eased;
      final left = t.x * size.width;
      final rect = Rect.fromLTWH(left, size.height - h, w, h);
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          rect,
          topLeft: const Radius.circular(3),
          topRight: const Radius.circular(3),
        ),
        Paint()..color = body[t.layer].withValues(alpha: bodyAlpha[t.layer]),
      );

      // Windows: a grid whose cells flicker out of phase with each other.
      if (eased < 0.6) continue;
      const cw = 9.0, ch = 12.0, gapX = 6.0, gapY = 6.0;
      final cols = ((w - 8) / (cw + gapX)).floor();
      final rows = ((h - 12) / (ch + gapY)).floor();
      for (var r = 0; r < rows; r++) {
        for (var c = 0; c < cols; c++) {
          final seed = (i * 37 + r * 17 + c * 13) % 11;
          if (seed < 3) continue; // dark windows
          final phase = seed * 0.9;
          final pulse = (math.sin(glow * math.pi * 2 + phase) + 1) / 2;
          final alpha =
              (0.25 + 0.75 * pulse) *
              (t.layer == 0
                  ? 0.45
                  : t.layer == 1
                  ? 0.75
                  : 1.0);
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(
                left + 6 + c * (cw + gapX),
                size.height - h + 8 + r * (ch + gapY),
                cw,
                ch,
              ),
              const Radius.circular(1.5),
            ),
            Paint()..color = windowColor.withValues(alpha: alpha * eased),
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(SkylinePainter old) =>
      old.rise != rise || old.glow != glow || old.dark != dark;
}
