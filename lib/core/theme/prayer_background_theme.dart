import 'dart:ui' show lerpDouble;

import 'package:flutter/painting.dart';

import '../models/prayer_times.dart';

enum PrayerBackgroundPhase { fajr, dhuhr, asr, maghrib, isha }

class PrayerBackgroundPhaseState {
  const PrayerBackgroundPhaseState({
    required this.phase,
    required this.progress,
  });

  final PrayerBackgroundPhase phase;
  final double progress;
}

class PrayerBackgroundConfig {
  const PrayerBackgroundConfig({
    required this.topColor,
    required this.middleColor,
    required this.bottomColor,
    required this.gradientStops,
    required this.gradientBegin,
    required this.gradientEnd,
    required this.glowColor,
    required this.glowAlignment,
    required this.glowRadius,
    required this.glowOpacity,
    required this.showStars,
    required this.starsOpacity,
  });

  final Color topColor;
  final Color middleColor;
  final Color bottomColor;
  final List<double> gradientStops;
  final Alignment gradientBegin;
  final Alignment gradientEnd;
  final Color glowColor;
  final Alignment glowAlignment;
  final double glowRadius;
  final double glowOpacity;
  final bool showStars;
  final double starsOpacity;

  static PrayerBackgroundConfig lerp(
    PrayerBackgroundConfig a,
    PrayerBackgroundConfig b,
    double t,
  ) {
    return PrayerBackgroundConfig(
      topColor: Color.lerp(a.topColor, b.topColor, t)!,
      middleColor: Color.lerp(a.middleColor, b.middleColor, t)!,
      bottomColor: Color.lerp(a.bottomColor, b.bottomColor, t)!,
      gradientStops: [
        lerpDouble(a.gradientStops[0], b.gradientStops[0], t)!,
        lerpDouble(a.gradientStops[1], b.gradientStops[1], t)!,
        lerpDouble(a.gradientStops[2], b.gradientStops[2], t)!,
      ],
      gradientBegin: Alignment.lerp(a.gradientBegin, b.gradientBegin, t)!,
      gradientEnd: Alignment.lerp(a.gradientEnd, b.gradientEnd, t)!,
      glowColor: Color.lerp(a.glowColor, b.glowColor, t)!,
      glowAlignment: Alignment.lerp(a.glowAlignment, b.glowAlignment, t)!,
      glowRadius: lerpDouble(a.glowRadius, b.glowRadius, t)!,
      glowOpacity: lerpDouble(a.glowOpacity, b.glowOpacity, t)!,
      showStars: t < 0.5 ? a.showStars : b.showStars,
      starsOpacity: lerpDouble(a.starsOpacity, b.starsOpacity, t)!,
    );
  }

  PrayerBackgroundConfig withTimeProgress(double progress) {
    final clamped = progress.clamp(0.0, 1.0);
    final drift = (clamped - 0.5) * 0.08;
    final opacityBoost = 0.9 + (0.1 * clamped);
    return PrayerBackgroundConfig(
      topColor: _shade(topColor, 0.05 * (0.5 - clamped)),
      middleColor: _shade(middleColor, 0.04 * (0.5 - clamped)),
      bottomColor: _shade(bottomColor, 0.03 * (0.5 - clamped)),
      gradientStops: gradientStops,
      gradientBegin: Alignment(gradientBegin.x + drift, gradientBegin.y),
      gradientEnd: Alignment(gradientEnd.x - drift, gradientEnd.y),
      glowColor: glowColor,
      glowAlignment: Alignment(
        glowAlignment.x,
        glowAlignment.y + (drift * 0.3),
      ),
      glowRadius: glowRadius * (0.96 + (clamped * 0.08)),
      glowOpacity: glowOpacity * opacityBoost,
      showStars: showStars,
      starsOpacity: starsOpacity * (0.9 + (clamped * 0.2)),
    );
  }

  static Color _shade(Color input, double amount) {
    if (amount == 0) {
      return input;
    }
    if (amount > 0) {
      return Color.lerp(input, const Color(0xFFFFFFFF), amount) ?? input;
    }
    return Color.lerp(input, const Color(0xFF000000), amount.abs()) ?? input;
  }
}

class PrayerBackgroundTheme {
  static PrayerBackgroundConfig configFor(PrayerBackgroundPhase phase) {
    switch (phase) {
      case PrayerBackgroundPhase.fajr:
        return const PrayerBackgroundConfig(
          topColor: Color(0xFF102A43),
          middleColor: Color(0xFF1B4A67),
          bottomColor: Color(0xFF398383),
          gradientStops: [0.0, 0.52, 1.0],
          gradientBegin: Alignment(-0.8, -1.0),
          gradientEnd: Alignment(0.9, 1.0),
          glowColor: Color(0xFFF4C48A),
          glowAlignment: Alignment(0.0, 1.05),
          glowRadius: 0.8,
          glowOpacity: 0.2,
          showStars: false,
          starsOpacity: 0.0,
        );
      case PrayerBackgroundPhase.dhuhr:
        return const PrayerBackgroundConfig(
          topColor: Color(0xFF1A464B),
          middleColor: Color(0xFF2E6968),
          bottomColor: Color(0xFF4A8A87),
          gradientStops: [0.0, 0.5, 1.0],
          gradientBegin: Alignment(-0.7, -1.0),
          gradientEnd: Alignment(1.0, 0.95),
          glowColor: Color(0xFFD6EED7),
          glowAlignment: Alignment(-0.2, 0.95),
          glowRadius: 0.66,
          glowOpacity: 0.1,
          showStars: false,
          starsOpacity: 0.0,
        );
      case PrayerBackgroundPhase.asr:
        return const PrayerBackgroundConfig(
          topColor: Color(0xFF22423A),
          middleColor: Color(0xFF4D6D47),
          bottomColor: Color(0xFF876D46),
          gradientStops: [0.0, 0.53, 1.0],
          gradientBegin: Alignment(-1.0, -0.95),
          gradientEnd: Alignment(0.95, 1.0),
          glowColor: Color(0xFFE0B36A),
          glowAlignment: Alignment(0.2, 0.98),
          glowRadius: 0.64,
          glowOpacity: 0.13,
          showStars: false,
          starsOpacity: 0.0,
        );
      case PrayerBackgroundPhase.maghrib:
        return const PrayerBackgroundConfig(
          topColor: Color(0xFF17312B),
          middleColor: Color(0xFF39513E),
          bottomColor: Color(0xFF87523B),
          gradientStops: [0.0, 0.56, 1.0],
          gradientBegin: Alignment(-0.95, -1.0),
          gradientEnd: Alignment(1.0, 1.0),
          glowColor: Color(0xFFF09A60),
          glowAlignment: Alignment(0.05, 1.03),
          glowRadius: 0.72,
          glowOpacity: 0.18,
          showStars: false,
          starsOpacity: 0.0,
        );
      case PrayerBackgroundPhase.isha:
        return const PrayerBackgroundConfig(
          topColor: Color(0xFF081729),
          middleColor: Color(0xFF0C2937),
          bottomColor: Color(0xFF10353A),
          gradientStops: [0.0, 0.52, 1.0],
          gradientBegin: Alignment(-0.6, -1.0),
          gradientEnd: Alignment(0.9, 1.0),
          glowColor: Color(0xFF7EA3C2),
          glowAlignment: Alignment(0.0, -0.95),
          glowRadius: 0.58,
          glowOpacity: 0.08,
          showStars: true,
          starsOpacity: 0.95,
        );
    }
  }

  static PrayerBackgroundPhaseState resolve({
    required DateTime now,
    required PrayerTimes? prayerTimes,
  }) {
    if (prayerTimes == null) {
      return _fallbackPhaseState(now);
    }

    final date = DateTime(now.year, now.month, now.day);
    final endOfDay = date.add(const Duration(days: 1));

    if (now.isBefore(prayerTimes.fajr)) {
      return _segmentState(
        phase: PrayerBackgroundPhase.isha,
        now: now,
        start: date,
        end: prayerTimes.fajr,
      );
    }

    if (now.isBefore(prayerTimes.dhuhr)) {
      return _segmentState(
        phase: PrayerBackgroundPhase.fajr,
        now: now,
        start: prayerTimes.fajr,
        end: prayerTimes.dhuhr,
      );
    }

    if (now.isBefore(prayerTimes.asr)) {
      return _segmentState(
        phase: PrayerBackgroundPhase.dhuhr,
        now: now,
        start: prayerTimes.dhuhr,
        end: prayerTimes.asr,
      );
    }

    if (now.isBefore(prayerTimes.maghrib)) {
      return _segmentState(
        phase: PrayerBackgroundPhase.asr,
        now: now,
        start: prayerTimes.asr,
        end: prayerTimes.maghrib,
      );
    }

    if (now.isBefore(prayerTimes.isha)) {
      return _segmentState(
        phase: PrayerBackgroundPhase.maghrib,
        now: now,
        start: prayerTimes.maghrib,
        end: prayerTimes.isha,
      );
    }

    return _segmentState(
      phase: PrayerBackgroundPhase.isha,
      now: now,
      start: prayerTimes.isha,
      end: endOfDay,
    );
  }

  static PrayerBackgroundPhaseState _fallbackPhaseState(DateTime now) {
    final hour = now.hour;
    if (hour < 5) {
      return const PrayerBackgroundPhaseState(
        phase: PrayerBackgroundPhase.isha,
        progress: 0.45,
      );
    }
    if (hour < 12) {
      return const PrayerBackgroundPhaseState(
        phase: PrayerBackgroundPhase.fajr,
        progress: 0.52,
      );
    }
    if (hour < 15) {
      return const PrayerBackgroundPhaseState(
        phase: PrayerBackgroundPhase.dhuhr,
        progress: 0.5,
      );
    }
    if (hour < 18) {
      return const PrayerBackgroundPhaseState(
        phase: PrayerBackgroundPhase.asr,
        progress: 0.5,
      );
    }
    if (hour < 20) {
      return const PrayerBackgroundPhaseState(
        phase: PrayerBackgroundPhase.maghrib,
        progress: 0.45,
      );
    }
    return const PrayerBackgroundPhaseState(
      phase: PrayerBackgroundPhase.isha,
      progress: 0.4,
    );
  }

  static PrayerBackgroundPhaseState _segmentState({
    required PrayerBackgroundPhase phase,
    required DateTime now,
    required DateTime start,
    required DateTime end,
  }) {
    final total = end.difference(start).inMilliseconds;
    if (total <= 0) {
      return PrayerBackgroundPhaseState(phase: phase, progress: 0.5);
    }

    final elapsed = now.difference(start).inMilliseconds.clamp(0, total);
    final progress = elapsed / total;
    return PrayerBackgroundPhaseState(
      phase: phase,
      progress: progress.clamp(0.0, 1.0),
    );
  }
}
