import 'dart:io';

import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart' as ph;

import 'notification_service.dart';

enum AppPermissionStatus { granted, denied, permanentlyDenied, serviceDisabled }

class PermissionService {
  static const MethodChannel _androidSettingsChannel = MethodChannel(
    'adhan/android_settings',
  );

  Future<bool?> _isAndroidNotificationRuntimePermissionGranted() async {
    if (!Platform.isAndroid) {
      return null;
    }

    try {
      return await _androidSettingsChannel.invokeMethod<bool>(
        'isNotificationPermissionGranted',
      );
    } catch (_) {
      return null;
    }
  }

  Future<bool?> _requestAndroidNotificationPermissionNative() async {
    if (!Platform.isAndroid) {
      return null;
    }

    try {
      return await _androidSettingsChannel.invokeMethod<bool>(
        'requestNotificationPermissionNative',
      );
    } catch (_) {
      return null;
    }
  }

  Future<bool?> _isAndroidNotificationsEnabledByManager() async {
    if (!Platform.isAndroid) {
      return null;
    }

    try {
      return await _androidSettingsChannel.invokeMethod<bool>(
        'isNotificationsEnabledByManager',
      );
    } catch (_) {
      return null;
    }
  }

  Future<bool?> _isAndroidLocationRuntimePermissionGranted() async {
    if (!Platform.isAndroid) {
      return null;
    }

    try {
      return await _androidSettingsChannel.invokeMethod<bool>(
        'isLocationPermissionGranted',
      );
    } catch (_) {
      return null;
    }
  }

  Future<AppPermissionStatus> checkLocationPermission() async {
    final nativeGranted = await _isAndroidLocationRuntimePermissionGranted();
    if (nativeGranted == false) {
      return AppPermissionStatus.denied;
    }

    final permission = await Geolocator.checkPermission();
    final mapped = _mapLocationPermission(permission);
    if (mapped != AppPermissionStatus.granted) {
      return mapped;
    }

    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    return serviceEnabled
        ? AppPermissionStatus.granted
        : AppPermissionStatus.serviceDisabled;
  }

  Future<AppPermissionStatus> requestLocationPermission() async {
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.unableToDetermine) {
      permission = await Geolocator.requestPermission();
    }

    final mapped = _mapLocationPermission(permission);
    if (mapped != AppPermissionStatus.granted) {
      return mapped;
    }

    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    return serviceEnabled
        ? AppPermissionStatus.granted
        : AppPermissionStatus.serviceDisabled;
  }

  Future<bool> checkNotificationPermission(
    NotificationService notificationService,
  ) async {
    final nativeGranted =
        await _isAndroidNotificationRuntimePermissionGranted();
    if (nativeGranted == true) {
      return true;
    }

    final managerEnabled = await _isAndroidNotificationsEnabledByManager();
    if (managerEnabled == true) {
      return true;
    }

    if (Platform.isAndroid || Platform.isIOS) {
      try {
        final status = await ph.Permission.notification.status;
        if (status.isGranted) {
          return true;
        }
      } catch (_) {
        // Fallback below.
      }
    }

    return notificationService.hasNotificationPermission();
  }

  Future<bool> requestNotificationPermission(
    NotificationService notificationService,
  ) async {
    final nativeBeforeRequest =
        await _isAndroidNotificationRuntimePermissionGranted();
    if (nativeBeforeRequest == true) {
      return true;
    }

    final managerEnabledBeforeRequest =
        await _isAndroidNotificationsEnabledByManager();
    if (managerEnabledBeforeRequest == true) {
      return true;
    }

    final nativeRequestResult =
        await _requestAndroidNotificationPermissionNative();
    if (nativeRequestResult == true) {
      return true;
    }

    if (Platform.isAndroid || Platform.isIOS) {
      try {
        final initialStatus = await ph.Permission.notification.status;
        if (initialStatus.isGranted) {
          return true;
        }

        final requestedStatus = await ph.Permission.notification.request();
        if (requestedStatus.isGranted) {
          return true;
        }
      } catch (_) {
        // Fallback below.
      }
    }

    final nativeAfterRequest =
        await _isAndroidNotificationRuntimePermissionGranted();
    if (nativeAfterRequest == true) {
      return true;
    }

    final managerEnabledAfterRequest =
        await _isAndroidNotificationsEnabledByManager();
    if (managerEnabledAfterRequest == true) {
      return true;
    }

    final requested = await notificationService.requestNotificationPermission();
    if (requested) {
      return true;
    }

    return notificationService.hasNotificationPermission();
  }

  Future<void> openAppSettingsPage() async {
    await Geolocator.openAppSettings();
  }

  Future<void> openLocationSettingsPage() async {
    await Geolocator.openLocationSettings();
  }

  Future<bool> isIgnoringBatteryOptimizations() async {
    if (!Platform.isAndroid) {
      return true;
    }

    try {
      return await _androidSettingsChannel.invokeMethod<bool>(
            'isIgnoringBatteryOptimizations',
          ) ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> requestIgnoreBatteryOptimizations() async {
    if (!Platform.isAndroid) {
      return true;
    }

    try {
      return await _androidSettingsChannel.invokeMethod<bool>(
            'requestIgnoreBatteryOptimizations',
          ) ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<void> openBatteryOptimizationSettingsPage() async {
    if (!Platform.isAndroid) {
      return;
    }

    try {
      await _androidSettingsChannel.invokeMethod<void>(
        'openBatteryOptimizationSettings',
      );
    } catch (_) {
      // Ignore and keep app usable.
    }
  }

  Future<void> openExactAlarmSettingsPage() async {
    if (!Platform.isAndroid) {
      return;
    }

    try {
      await _androidSettingsChannel.invokeMethod<void>(
        'openExactAlarmSettings',
      );
    } catch (_) {
      // Ignore and keep app usable.
    }
  }

  AppPermissionStatus _mapLocationPermission(LocationPermission permission) {
    switch (permission) {
      case LocationPermission.always:
      case LocationPermission.whileInUse:
        return AppPermissionStatus.granted;
      case LocationPermission.deniedForever:
        return AppPermissionStatus.permanentlyDenied;
      case LocationPermission.denied:
      case LocationPermission.unableToDetermine:
        return AppPermissionStatus.denied;
    }
  }
}
