import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import '../core/models/prayer_times.dart';
import '../core/theme/prayer_background_theme.dart';

class PrayerAnimatedBackground extends ImplicitlyAnimatedWidget {
  const PrayerAnimatedBackground({
    required this.now,
    required this.prayerTimes,
    super.duration = const Duration(milliseconds: 760),
    super.curve = Curves.easeInOutCubic,
    this.readabilityOverlayStrength = 0.22,
    super.key,
  });

  final DateTime now;
  final PrayerTimes? prayerTimes;
  final double readabilityOverlayStrength;

  @override
  AnimatedWidgetBaseState<PrayerAnimatedBackground> createState() =>
      _PrayerAnimatedBackgroundState();
}

class _PrayerAnimatedBackgroundState
    extends AnimatedWidgetBaseState<PrayerAnimatedBackground> {
  PrayerBackgroundConfigTween? _backgroundTween;

  PrayerBackgroundPhaseState get _phaseState => PrayerBackgroundTheme.resolve(
    now: widget.now,
    prayerTimes: widget.prayerTimes,
  );

  @override
  void forEachTween(TweenVisitor<dynamic> visitor) {
    final target = PrayerBackgroundTheme.configFor(_phaseState.phase);
    _backgroundTween =
        visitor(
              _backgroundTween,
              target,
              (dynamic value) => PrayerBackgroundConfigTween(
                begin: value as PrayerBackgroundConfig,
              ),
            )
            as PrayerBackgroundConfigTween?;
  }

  @override
  Widget build(BuildContext context) {
    final baseConfig =
        _backgroundTween?.evaluate(animation) ??
        PrayerBackgroundTheme.configFor(_phaseState.phase);
    final config = baseConfig.withTimeProgress(_phaseState.progress);
    final readabilityStrength = widget.readabilityOverlayStrength.clamp(
      0.0,
      0.45,
    );

    return RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: config.gradientBegin,
                end: config.gradientEnd,
                colors: [
                  config.topColor,
                  config.middleColor,
                  config.bottomColor,
                ],
                stops: config.gradientStops,
              ),
            ),
          ),
          _GlowLayer(config: config),
          _ReadabilityOverlay(strength: readabilityStrength),
          if (config.showStars)
            _StarsLayer(opacity: config.starsOpacity.clamp(0.0, 1.0)),
        ],
      ),
    );
  }
}

class _GlowLayer extends StatelessWidget {
  const _GlowLayer({required this.config});

  final PrayerBackgroundConfig config;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Align(
        alignment: config.glowAlignment,
        child: FractionallySizedBox(
          widthFactor: config.glowRadius,
          heightFactor: config.glowRadius,
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  config.glowColor.withValues(alpha: config.glowOpacity),
                  config.glowColor.withValues(alpha: 0.0),
                ],
                stops: const [0.0, 1.0],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ReadabilityOverlay extends StatelessWidget {
  const _ReadabilityOverlay({required this.strength});

  final double strength;

  @override
  Widget build(BuildContext context) {
    final topAlpha = (0.24 + (strength * 0.25)).clamp(0.0, 0.56);
    final topBlendAlpha = (topAlpha * 0.45).clamp(0.0, 0.35);
    final middleAlpha = (0.08 + (strength * 0.13)).clamp(0.0, 0.3);
    final bottomAlpha = (0.22 + (strength * 0.3)).clamp(0.0, 0.58);

    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.black.withValues(alpha: topAlpha),
              Colors.black.withValues(alpha: topBlendAlpha),
              Colors.transparent,
              Colors.black.withValues(alpha: middleAlpha),
              Colors.black.withValues(alpha: bottomAlpha),
            ],
            stops: const [0.0, 0.12, 0.34, 0.7, 1.0],
          ),
        ),
      ),
    );
  }
}

class _StarsLayer extends StatefulWidget {
  const _StarsLayer({required this.opacity});

  final double opacity;

  @override
  State<_StarsLayer> createState() => _StarsLayerState();
}

class _StarsLayerState extends State<_StarsLayer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _twinkleController = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 12),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _twinkleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _twinkleController,
          builder: (_, __) {
            final pulse =
                (math.sin(_twinkleController.value * 2 * math.pi) + 1) * 0.5;
            final ambientOpacity =
                (lerpDouble(0.05, 0.12, pulse) ?? 0.08) *
                widget.opacity.clamp(0.0, 1.0);
            return CustomPaint(
              painter: _NightStarsPainter(
                baseOpacity: ambientOpacity.clamp(0.0, 1.0),
                twinkleValue: _twinkleController.value,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _NightStarsPainter extends CustomPainter {
  _NightStarsPainter({required this.baseOpacity, required this.twinkleValue});

  final double baseOpacity;
  final double twinkleValue;

  static const List<Offset> _starAnchors = [
    Offset(0.1, 0.14),
    Offset(0.22, 0.1),
    Offset(0.32, 0.16),
    Offset(0.44, 0.08),
    Offset(0.56, 0.15),
    Offset(0.68, 0.11),
    Offset(0.8, 0.17),
    Offset(0.9, 0.12),
    Offset(0.15, 0.22),
    Offset(0.27, 0.27),
    Offset(0.38, 0.23),
    Offset(0.5, 0.29),
    Offset(0.63, 0.24),
    Offset(0.74, 0.28),
    Offset(0.86, 0.22),
    Offset(0.11, 0.35),
    Offset(0.24, 0.4),
    Offset(0.36, 0.37),
    Offset(0.5, 0.42),
    Offset(0.64, 0.36),
    Offset(0.76, 0.41),
    Offset(0.89, 0.34),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;
    final cycle = twinkleValue * 2 * math.pi;

    for (var index = 0; index < _starAnchors.length; index++) {
      final anchor = _starAnchors[index];
      final twinkle = (math.sin(cycle + (index * 0.55)) + 1) * 0.5;
      final microTwinkle = 0.94 + (twinkle * 0.12);
      final opacity = (baseOpacity * microTwinkle).clamp(0.0, 1.0);
      paint.color = Colors.white.withValues(alpha: opacity);

      final radius = switch (index % 3) {
        0 => 1.6,
        1 => 1.1,
        _ => 0.85,
      };
      canvas.drawCircle(
        Offset(anchor.dx * size.width, anchor.dy * size.height),
        radius,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _NightStarsPainter oldDelegate) {
    return oldDelegate.baseOpacity != baseOpacity ||
        oldDelegate.twinkleValue != twinkleValue;
  }
}

class PrayerBackgroundConfigTween extends Tween<PrayerBackgroundConfig> {
  PrayerBackgroundConfigTween({required PrayerBackgroundConfig begin})
    : super(begin: begin, end: begin);

  @override
  PrayerBackgroundConfig lerp(double t) {
    final a = begin;
    final b = end;
    if (a == null || b == null) {
      return PrayerBackgroundTheme.configFor(PrayerBackgroundPhase.isha);
    }
    return PrayerBackgroundConfig.lerp(a, b, t);
  }
}
