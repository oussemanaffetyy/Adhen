import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lottie/lottie.dart';
import 'package:provider/provider.dart';

import '../../core/models/prayer_times.dart';
import '../../core/state/app_state.dart';
import '../../core/utils/date_utils.dart';
import '../../widgets/animated_prayer_background.dart';
import '../../widgets/credit_footer.dart';
import '../../widgets/prayer_card.dart';
import '../../widgets/skeleton_loading.dart';
import '../settings/settings_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  String? _hapticPrayerKey;
  bool _showPullRefreshAnimation = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      unawaited(context.read<AppState>().requestStartupPermissionsIfNeeded());
      unawaited(context.read<AppState>().ensureFreshForToday());
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(context.read<AppState>().requestStartupPermissionsIfNeeded());
      unawaited(context.read<AppState>().refreshPermissionsFromSystem());
      context.read<AppState>().ensureFreshForToday();
    }
  }

  void _triggerSoftHapticIfNeeded(AppState appState) {
    final nextPrayer = appState.nextPrayerInfo;
    if (nextPrayer == null) {
      _hapticPrayerKey = null;
      return;
    }

    final reminderKey =
        '${nextPrayer.prayer.name}_${nextPrayer.time.toIso8601String()}';
    if (nextPrayer.remaining.inSeconds <= 0) {
      return;
    }

    if (nextPrayer.remaining.inSeconds <= 300 &&
        _hapticPrayerKey != reminderKey) {
      _hapticPrayerKey = reminderKey;
      HapticFeedback.lightImpact();
    }
  }

  void _onRefreshStatusChange(RefreshIndicatorStatus? status) {
    final shouldShow =
        status == RefreshIndicatorStatus.drag ||
        status == RefreshIndicatorStatus.armed ||
        status == RefreshIndicatorStatus.snap ||
        status == RefreshIndicatorStatus.refresh;
    if (shouldShow == _showPullRefreshAnimation || !mounted) {
      return;
    }
    setState(() {
      _showPullRefreshAnimation = shouldShow;
    });
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final prayerTimes = appState.prayerTimes;
    final topInset = MediaQuery.of(context).padding.top + kToolbarHeight + 8;
    final refreshIndicatorTop = (topInset - 42).clamp(8.0, 140.0).toDouble();
    _triggerSoftHapticIfNeeded(appState);

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: Colors.white.withValues(alpha: 0.95),
        title: _AppBarDateTitle(
          date: prayerTimes?.date ?? appState.now,
          hijriDate: prayerTimes?.hijriDate,
        ),
        actions: [
          IconButton(
            tooltip: 'الإعدادات',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const SettingsPage()),
              );
            },
            icon: const Icon(Icons.tune),
          ),
        ],
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: PrayerAnimatedBackground(
              now: appState.now,
              prayerTimes: prayerTimes,
            ),
          ),
          RefreshIndicator.noSpinner(
            onRefresh: appState.refreshTimings,
            onStatusChange: _onRefreshStatusChange,
            child: appState.isLoading && prayerTimes == null
                ? Padding(
                    padding: EdgeInsets.only(top: topInset),
                    child: const SkeletonLoading(),
                  )
                : _HomeContent(appState: appState, topInset: topInset),
          ),
          IgnorePointer(
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeInOut,
              opacity: _showPullRefreshAnimation ? 1 : 0,
              child: Align(
                alignment: Alignment.topCenter,
                child: Padding(
                  padding: EdgeInsets.only(top: refreshIndicatorTop),
                  child: SizedBox(
                    width: 42,
                    height: 42,
                    child: _RefreshAnimation(),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RefreshAnimation extends StatelessWidget {
  const _RefreshAnimation();

  @override
  Widget build(BuildContext context) {
    return Lottie.asset(
      'assets/animation/splash.json',
      fit: BoxFit.contain,
      repeat: true,
      animate: true,
    );
  }
}

class _HomeContent extends StatelessWidget {
  const _HomeContent({required this.appState, required this.topInset});

  final AppState appState;
  final double topInset;

  @override
  Widget build(BuildContext context) {
    final prayerTimes = appState.prayerTimes;
    final needsLocationPermission = !appState.isLocationGranted;
    final needsNotificationPermission = !appState.notificationPermissionGranted;

    if (prayerTimes == null) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(20, topInset, 20, 20),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('لا توجد بيانات متاحة حاليًا.'),
                  const SizedBox(height: 8),
                  Text(
                    appState.errorMessage ??
                        'اسحب للأسفل لتحديث مواقيت الصلاة من جديد.',
                  ),
                  const SizedBox(height: 12),
                  if (needsLocationPermission) ...[
                    FilledButton(
                      onPressed: appState.requestLocationPermission,
                      child: const Text('تفعيل إذن الموقع'),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: appState.openAppSettings,
                      child: const Text('فتح إعدادات التطبيق'),
                    ),
                  ] else
                    FilledButton(
                      onPressed: appState.refreshTimings,
                      child: const Text('تحديث المواقيت'),
                    ),
                  if (needsNotificationPermission) ...[
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: appState.requestNotificationPermission,
                      child: const Text('تفعيل إذن الإشعارات'),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const CreditFooter(topPadding: 14, bottomPadding: 24),
        ],
      );
    }

    final nextPrayer = appState.nextPrayerInfo;
    final nextPrayerProgress = nextPrayer == null
        ? 0.0
        : _calculateNextPrayerProgress(
            prayerTimes: prayerTimes,
            nextPrayer: nextPrayer,
            now: appState.now,
          );

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(18, topInset, 18, 0),
      children: [
        if (needsNotificationPermission) ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  const Icon(Icons.notifications_off_outlined),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text('إشعارات الصلاة غير مفعّلة. فعّلها الآن.'),
                  ),
                  FilledButton(
                    onPressed: appState.requestNotificationPermission,
                    child: const Text('تفعيل'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
        _HeaderCard(appState: appState),
        if (appState.errorMessage != null) ...[
          const SizedBox(height: 8),
          Card(
            color: Theme.of(context).colorScheme.errorContainer,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                appState.errorMessage!,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onErrorContainer,
                ),
              ),
            ),
          ),
        ],
        const SizedBox(height: 14),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          switchInCurve: Curves.easeInOut,
          switchOutCurve: Curves.easeInOut,
          transitionBuilder: (child, animation) {
            final scale = Tween<double>(begin: 0.98, end: 1).animate(
              CurvedAnimation(parent: animation, curve: Curves.easeInOut),
            );
            return FadeTransition(
              opacity: animation,
              child: ScaleTransition(scale: scale, child: child),
            );
          },
          child: nextPrayer == null
              ? const _NoUpcomingPrayerCard(key: ValueKey('no-next-prayer'))
              : _NextPrayerCard(
                  key: ValueKey(
                    '${nextPrayer.prayer.name}_${nextPrayer.time.toIso8601String()}',
                  ),
                  nextPrayer: nextPrayer,
                  progress: nextPrayerProgress,
                ),
        ),
        const SizedBox(height: 14),
        for (final entry in prayerTimes.displayPrayers.entries)
          PrayerCard(
            name: entry.key.label,
            time: AppDateUtils.formatTime(entry.value),
            isNext: nextPrayer?.prayer == entry.key,
            isPassed: !entry.value.isAfter(appState.now),
          ),
        const CreditFooter(topPadding: 16, bottomPadding: 22),
      ],
    );
  }
}

class _NextPrayerCard extends StatelessWidget {
  const _NextPrayerCard({
    required this.nextPrayer,
    required this.progress,
    super.key,
  });

  final NextPrayerInfo nextPrayer;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final urgencyLevel = _calculateUrgencyLevel(nextPrayer.remaining);
    final baseTop = isDark
        ? const Color(0xFF102923)
        : colorScheme.primaryContainer;
    final baseBottom = isDark
        ? const Color(0xFF14332B)
        : colorScheme.secondaryContainer;
    final ambientBottom = Color.lerp(
      baseBottom,
      const Color(0xFFD1BC8B),
      isDark ? urgencyLevel * 0.12 : urgencyLevel * 0.08,
    )!;
    final gradient = LinearGradient(
      colors: [
        Color.lerp(baseTop, Colors.black, isDark ? 0.04 : 0.03)!,
        Color.lerp(ambientBottom, Colors.white, isDark ? 0.03 : 0.04)!,
      ],
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
    );
    final borderColor = Color.lerp(
      colorScheme.primary.withValues(alpha: 0.34),
      const Color(0xFFD1BC8B).withValues(alpha: isDark ? 0.42 : 0.34),
      urgencyLevel * 0.35,
    )!;
    return Container(
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor),
        boxShadow: [
          BoxShadow(
            color: colorScheme.primary.withValues(alpha: isDark ? 0.16 : 0.1),
            blurRadius: 12,
            spreadRadius: 0.1,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              nextPrayer.prayer.label,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w600,
                fontSize: 26,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Text(
                    AppDateUtils.formatCountdown(nextPrayer.remaining),
                    style: theme.textTheme.displaySmall?.copyWith(
                      fontSize: 36,
                      fontWeight: FontWeight.w700,
                      height: 0.98,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Padding(
                  padding: const EdgeInsetsDirectional.only(top: 2),
                  child: _CountdownRing(
                    progress: progress,
                    prayerKey: nextPrayer.prayer.name,
                    urgencyLevel: urgencyLevel,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CountdownRing extends StatelessWidget {
  const _CountdownRing({
    required this.progress,
    required this.prayerKey,
    required this.urgencyLevel,
  });

  final double progress;
  final String prayerKey;
  final double urgencyLevel;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final ringColor = Color.lerp(
      colorScheme.primary.withValues(alpha: 0.88),
      const Color(0xFFD1BC8B),
      urgencyLevel * 0.45,
    )!;

    return SizedBox(
      width: 66,
      height: 66,
      child: Stack(
        alignment: Alignment.center,
        children: [
          TweenAnimationBuilder<double>(
            key: ValueKey(prayerKey),
            tween: Tween<double>(begin: 0, end: progress),
            duration: const Duration(milliseconds: 1000),
            curve: Curves.easeInOut,
            builder: (context, value, _) {
              return CircularProgressIndicator(
                value: value.clamp(0, 1),
                strokeWidth: 5,
                strokeCap: StrokeCap.round,
                backgroundColor: colorScheme.onSurface.withValues(alpha: 0.06),
                valueColor: AlwaysStoppedAnimation<Color>(ringColor),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _NoUpcomingPrayerCard extends StatelessWidget {
  const _NoUpcomingPrayerCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            Icon(
              Icons.check_circle_outline,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(width: 10),
            const Expanded(child: Text('انتهت جميع صلوات اليوم.')),
          ],
        ),
      ),
    );
  }
}

class _HeaderCard extends StatelessWidget {
  const _HeaderCard({required this.appState});

  final AppState appState;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Expanded(
              child: Text(
                appState.locationLabel,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w500,
                  fontSize: 16,
                ),
              ),
            ),
            TextButton(
              onPressed: appState.isLoading ? null : appState.refreshTimings,
              style: TextButton.styleFrom(
                minimumSize: const Size(0, 34),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 0,
                ),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.compact,
              ),
              child: Text(
                'تغيير الموقع',
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w500,
                  fontSize: 14,
                  color: colorScheme.primary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AppBarDateTitle extends StatelessWidget {
  const _AppBarDateTitle({required this.date, this.hijriDate});

  final DateTime date;
  final String? hijriDate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final titleColor =
        DefaultTextStyle.of(context).style.color ?? theme.colorScheme.onSurface;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          AppDateUtils.formatAppBarDate(date),
          style: theme.textTheme.titleMedium?.copyWith(
            color: titleColor,
            fontWeight: FontWeight.w500,
            fontSize: 22,
          ),
        ),
        if (hijriDate != null && hijriDate!.trim().isNotEmpty)
          const SizedBox(height: 2),
        if (hijriDate != null && hijriDate!.trim().isNotEmpty)
          Text(
            AppDateUtils.toWesternDigits(hijriDate!),
            style: theme.textTheme.labelSmall?.copyWith(
              color: titleColor.withValues(alpha: 0.64),
              fontWeight: FontWeight.w400,
              fontSize: 14,
            ),
          ),
      ],
    );
  }
}

double _calculateUrgencyLevel(Duration remaining) {
  final seconds = remaining.inSeconds;
  if (seconds <= 0) {
    return 1;
  }
  if (seconds >= 3600) {
    return 0;
  }
  return (3600 - seconds) / 3600;
}

double _calculateNextPrayerProgress({
  required PrayerTimes prayerTimes,
  required NextPrayerInfo nextPrayer,
  required DateTime now,
}) {
  final prayers = prayerTimes.mandatoryPrayers.entries.toList();
  final nextIndex = prayers.indexWhere(
    (entry) => entry.key == nextPrayer.prayer,
  );
  if (nextIndex == -1) {
    return 0;
  }

  final segmentStart = nextIndex == 0
      ? DateTime(
          prayerTimes.date.year,
          prayerTimes.date.month,
          prayerTimes.date.day,
        )
      : prayers[nextIndex - 1].value;

  final totalSeconds = nextPrayer.time.difference(segmentStart).inSeconds;
  if (totalSeconds <= 0) {
    return 1;
  }

  final elapsedSeconds = now
      .difference(segmentStart)
      .inSeconds
      .clamp(0, totalSeconds);
  return elapsedSeconds / totalSeconds;
}
