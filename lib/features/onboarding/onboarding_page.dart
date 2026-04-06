import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/services/permission_service.dart';
import '../../core/state/app_state.dart';
import '../../widgets/permission_card.dart';

class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key});

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  int _step = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(_lifecycleObserver);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(_lifecycleObserver);
    _lifecycleObserver.dispose();
    super.dispose();
  }

  late final _OnboardingLifecycleObserver _lifecycleObserver =
      _OnboardingLifecycleObserver(
        onResumed: () async {
          if (!mounted) {
            return;
          }
          final appState = context.read<AppState>();
          await appState.refreshPermissionsFromSystem();
          if (appState.isOnboardingComplete) {
            await appState.ensureFreshForToday();
          }
        },
      );

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Theme.of(context).colorScheme.primaryContainer,
              Theme.of(context).colorScheme.surface,
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              const SizedBox(height: 20),
              Icon(
                Icons.nightlight_round,
                size: 40,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(height: 8),
              Text(
                'مرحبًا بك في تطبيق أذان',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 4),
              Text(
                'الخطوة ${_step + 1} من 2',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 24),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  child: _step == 0
                      ? _LocationStep(
                          key: const ValueKey('location-step'),
                          appState: appState,
                          onNext: () => setState(() => _step = 1),
                        )
                      : _NotificationStep(
                          key: const ValueKey('notification-step'),
                          appState: appState,
                          onBack: () => setState(() => _step = 0),
                        ),
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}

class _LocationStep extends StatelessWidget {
  const _LocationStep({
    required this.appState,
    required this.onNext,
    super.key,
  });

  final AppState appState;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final granted = appState.isLocationGranted;

    return PermissionCard(
      icon: Icons.location_on,
      title: 'إذن الموقع',
      description: 'نحتاج إلى الموقع لحساب مواقيت الصلاة بدقة حسب مكانك.',
      hint: _locationHint(appState.locationPermissionStatus),
      granted: granted,
      loading: appState.isLoading,
      primaryLabel: granted ? 'متابعة' : 'منح الإذن',
      onPrimary: () async {
        if (granted) {
          onNext();
          return;
        }

        await appState.requestLocationPermission();
        if (context.mounted && appState.isLocationGranted) {
          onNext();
        }
      },
      secondaryLabel:
          appState.locationPermissionStatus ==
              AppPermissionStatus.serviceDisabled
          ? 'تفعيل خدمات الموقع'
          : null,
      onSecondary:
          appState.locationPermissionStatus ==
              AppPermissionStatus.serviceDisabled
          ? appState.openLocationSettings
          : null,
      tertiaryLabel: granted ? null : 'فتح الإعدادات',
      onTertiary: granted ? null : appState.openAppSettings,
    );
  }

  String _locationHint(AppPermissionStatus status) {
    switch (status) {
      case AppPermissionStatus.granted:
        return 'تم منح إذن الموقع بنجاح.';
      case AppPermissionStatus.serviceDisabled:
        return 'خدمات الموقع متوقفة. يرجى تفعيلها ثم إعادة المحاولة.';
      case AppPermissionStatus.permanentlyDenied:
        return 'تم رفض الإذن نهائيًا. يمكنك تفعيله من إعدادات التطبيق.';
      case AppPermissionStatus.denied:
        return 'لم يتم منح إذن الموقع بعد.';
    }
  }
}

class _NotificationStep extends StatelessWidget {
  const _NotificationStep({
    required this.appState,
    required this.onBack,
    super.key,
  });

  final AppState appState;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final granted = appState.notificationPermissionGranted;

    return PermissionCard(
      icon: Icons.notifications_active,
      title: 'إذن الإشعارات',
      description: 'نحتاج الإشعارات لتذكيرك بدخول وقت الصلاة.',
      hint: granted
          ? 'تم منح إذن الإشعارات.'
          : 'يمكنك تفعيل الإشعارات الآن ليصلك التذكير في الوقت المناسب.',
      granted: granted,
      primaryLabel: granted ? 'متابعة' : 'منح الإذن',
      onPrimary: () async {
        if (granted) {
          await appState.refreshPermissionsFromSystem();
          if (!context.mounted) {
            return;
          }
          if (!appState.isOnboardingComplete) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('يلزم تفعيل إذن الموقع والإشعارات للمتابعة.'),
              ),
            );
            return;
          }
          await appState.ensureFreshForToday();
          return;
        }

        await appState.requestNotificationPermission();
        if (!context.mounted) {
          return;
        }

        if (appState.notificationPermissionGranted) {
          await appState.refreshPermissionsFromSystem();
          if (!context.mounted) {
            return;
          }
          if (!appState.isOnboardingComplete) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'تم تفعيل الإشعارات. يرجى التأكد من إذن الموقع للمتابعة.',
                ),
              ),
            );
            return;
          }
          await appState.ensureFreshForToday();
          return;
        }

        // بعض الأجهزة (خصوصًا MIUI) تتأخر في تحديث حالة الإذن بعد الضغط على السماح.
        await Future<void>.delayed(const Duration(milliseconds: 800));
        await appState.refreshPermissionsFromSystem();
        if (!context.mounted) {
          return;
        }

        if (appState.notificationPermissionGranted) {
          await appState.ensureFreshForToday();
          return;
        }

        await appState.completeNotificationOnboardingStep();
        if (!context.mounted) {
          return;
        }
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'سنواصل الآن. يمكنك تفعيل الإشعارات لاحقًا من الإعدادات إذا لزم.',
            ),
          ),
        );
        await appState.ensureFreshForToday();
      },
      secondaryLabel: 'رجوع',
      onSecondary: onBack,
      tertiaryLabel: granted ? null : 'فتح الإعدادات',
      onTertiary: granted ? null : appState.openAppSettings,
    );
  }
}

class _OnboardingLifecycleObserver with WidgetsBindingObserver {
  _OnboardingLifecycleObserver({required this.onResumed});

  final Future<void> Function() onResumed;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(onResumed());
    }
  }

  void dispose() {}
}
