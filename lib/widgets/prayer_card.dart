import 'package:flutter/material.dart';

class PrayerCard extends StatelessWidget {
  const PrayerCard({
    required this.name,
    required this.time,
    super.key,
    this.isNext = false,
    this.isPassed = false,
  });

  final String name;
  final String time;
  final bool isNext;
  final bool isPassed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final background = isNext
        ? LinearGradient(
            colors: [
              colorScheme.primaryContainer.withValues(alpha: 0.86),
              colorScheme.secondaryContainer.withValues(alpha: 0.72),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          )
        : LinearGradient(
            colors: [
              colorScheme.surface.withValues(alpha: 0.95),
              colorScheme.surfaceContainerHighest.withValues(alpha: 0.66),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          );

    final statusOpacity = isPassed
        ? 0.53
        : isNext
        ? 1.0
        : 0.9;

    return Opacity(
      opacity: statusOpacity,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: background,
          border: Border.all(
            color: isNext
                ? colorScheme.primary.withValues(alpha: 0.34)
                : colorScheme.outlineVariant.withValues(alpha: 0.55),
          ),
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            splashColor: colorScheme.primary.withValues(alpha: 0.08),
            highlightColor: Colors.transparent,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Text(
                          name,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w500,
                            fontSize: 16,
                          ),
                        ),
                        if (isNext) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: colorScheme.primary.withValues(
                                alpha: 0.12,
                              ),
                              borderRadius: BorderRadius.circular(24),
                            ),
                            child: Text(
                              'القادمة',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colorScheme.primary,
                                fontWeight: FontWeight.w500,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 82,
                    child: Text(
                      time,
                      textAlign: TextAlign.end,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                        fontSize: 18,
                        color: isPassed
                            ? colorScheme.onSurfaceVariant
                            : colorScheme.onSurface,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
