import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/design_tokens.dart';
import '../ui_env.dart';

/// 0.11.0: pulsing radar shown while looking for devices. Static icon when
/// the system asks for less motion (MediaQuery.disableAnimations, e.g.
/// Android "Remove animations", iOS "Reduce Motion").
class SearchingRadar extends StatefulWidget {
  const SearchingRadar({super.key, this.size = 28, this.animate});

  final double size;

  /// Null = animate unless reduced motion is on or [UiEnv.animations] is
  /// off (widget tests: an endless animation would stop pumpAndSettle).
  final bool? animate;

  @override
  State<SearchingRadar> createState() => _SearchingRadarState();
}

class _SearchingRadarState extends State<SearchingRadar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );

  bool _wanted(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return !reduce && (widget.animate ?? UiEnv.of(context).animations);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(SearchingRadar old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    if (_wanted(context)) {
      if (!_c.isAnimating) _c.repeat();
    } else {
      _c.stop();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    final moving = _wanted(context);
    return Semantics(
      label: 'Searching for devices',
      child: SizedBox.square(
        dimension: widget.size,
        child: moving
            ? AnimatedBuilder(
                animation: _c,
                builder: (_, _) => CustomPaint(
                  painter: _RadarPainter(_c.value, color),
                  child: Icon(
                    Icons.wifi_tethering,
                    size: widget.size * 0.55,
                    color: color,
                  ),
                ),
              )
            : Icon(Icons.wifi_find, size: widget.size * 0.8, color: color),
      ),
    );
  }
}

class _RadarPainter extends CustomPainter {
  _RadarPainter(this.t, this.color);
  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final maxR = math.min(size.width, size.height) / 2;
    for (var i = 0; i < 2; i++) {
      final p = (t + i / 2) % 1.0;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = color.withValues(alpha: (1 - p) * 0.8);
      canvas.drawCircle(c, maxR * (0.35 + 0.65 * p), paint);
    }
  }

  @override
  bool shouldRepaint(_RadarPainter old) => old.t != t || old.color != color;
}

/// Concentric obsidian rings with a crisp "YOU" dot. Static, so tests can settle.
class YouRadar extends StatelessWidget {
  const YouRadar({super.key, this.size = 280});

  final double size;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final b = Theme.of(context).brightness;
    final ring = IdColors.ring(b);
    return SizedBox.square(
      dimension: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(size: Size.square(size), painter: _YouRingsPainter(ring)),
          Container(
            width: size * 0.28,
            height: size * 0.28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: dark ? IdColors.darkSurfaceRaised : IdColors.lightSurface,
              border: Border.all(
                color: dark ? IdColors.accentBlue : IdColors.linkLight,
                width: 1.5,
              ),
            ),
            child: Text(
              'YOU',
              style: TextStyle(
                fontFamily: IdFonts.display,
                fontWeight: FontWeight.w700,
                fontSize: (size * 0.055).clamp(11, 16),
                color: dark ? IdColors.darkOnSurface : IdColors.lightOnSurface,
                letterSpacing: 1.0,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _YouRingsPainter extends CustomPainter {
  _YouRingsPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final maxR = size.shortestSide / 2;
    for (var i = 1; i <= 3; i++) {
      canvas.drawCircle(
        c,
        maxR * (0.38 + 0.2 * i),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = color.withValues(alpha: 0.85),
      );
    }
  }

  @override
  bool shouldRepaint(_YouRingsPainter old) => old.color != color;
}
