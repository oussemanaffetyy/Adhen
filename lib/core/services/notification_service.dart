import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/services.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../models/prayer_times.dart';

class NotificationDiagnostics {
  const NotificationDiagnostics({
    required this.notificationsEnabled,
    required this.canScheduleExact,
    required this.pendingCount,
    required this.timezoneName,
    required this.channelId,
    required this.channelFound,
    required this.channelMutedBySystem,
    required this.channelImportanceValue,
  });

  final bool notificationsEnabled;
  final bool canScheduleExact;
  final int pendingCount;
  final String timezoneName;
  final String channelId;
  final bool channelFound;
  final bool channelMutedBySystem;
  final int? channelImportanceValue;
}

class NotificationService {
  static const String _channelId = 'adhan_prayer_channel_v2';
  static const List<String> _legacyChannelIds = <String>[
    'adhan_prayer_channel',
  ];
  static const String _channelName = 'تذكير بمواقيت الصلاة';
  static const String _channelDescription = 'تنبيهات يومية لمواقيت الصلاة';
  static const List<String> _smallIconCandidates = <String>[
    'ic_notification',
    'ic_stat_adhan',
    'launch_background',
  ];
  static const int _notificationIdBase = 1000;
  static const Duration _latePrayerRecoveryWindow = Duration(minutes: 30);

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  String _smallIconInUse = _smallIconCandidates.first;
  final Set<String> _lateRecoveryTriggeredKeys = <String>{};

  Future<void> initialize() async {
    if (_initialized) {
      return;
    }

    tz_data.initializeTimeZones();
    await _configureLocalTimezone();

    var initialized = false;
    for (final iconName in _smallIconCandidates) {
      try {
        final androidSettings = AndroidInitializationSettings(iconName);
        const iosSettings = DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        );

        final initSettings = InitializationSettings(
          android: androidSettings,
          iOS: iosSettings,
        );

        await _plugin.initialize(initSettings);
        _smallIconInUse = iconName;
        initialized = true;
        debugPrint('[Adhan][Notif] initialized with icon=$_smallIconInUse');
        break;
      } on PlatformException catch (error) {
        final isInvalidIcon = error.code.toLowerCase() == 'invalid_icon';
        debugPrint(
          '[Adhan][Notif] init failed with icon=$iconName code=${error.code} message=${error.message}',
        );
        if (!isInvalidIcon) {
          rethrow;
        }
      }
    }

    if (!initialized) {
      throw PlatformException(
        code: 'invalid_icon',
        message: 'No valid Android notification icon found.',
      );
    }

    const channel = AndroidNotificationChannel(
      _channelId,
      _channelName,
      description: _channelDescription,
      importance: Importance.max,
    );

    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();

    for (final legacyId in _legacyChannelIds) {
      try {
        await android?.deleteNotificationChannel(legacyId);
      } catch (_) {
        // Keep compatibility on devices where channel deletion may fail.
      }
    }

    await android?.createNotificationChannel(channel);

    _initialized = true;
  }

  Future<void> _configureLocalTimezone() async {
    try {
      final rawTimezoneName = await FlutterTimezone.getLocalTimezone();
      final timezoneName = _normalizeTimezoneName(rawTimezoneName);
      tz.setLocalLocation(tz.getLocation(timezoneName));
    } catch (_) {
      tz.setLocalLocation(tz.UTC);
    }
  }

  String _normalizeTimezoneName(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      return 'UTC';
    }

    if (tz.timeZoneDatabase.locations.containsKey(trimmed)) {
      return trimmed;
    }

    final upper = trimmed.toUpperCase();
    if (upper == 'GMT' || upper == 'UTC') {
      return 'UTC';
    }

    final match = RegExp(
      r'^GMT([+-])(\d{1,2})(?::?(\d{2}))?$',
    ).firstMatch(upper);
    if (match != null) {
      final minutes = match.group(3);
      if (minutes == null || minutes == '00') {
        final originalSign = match.group(1) ?? '+';
        final reversedSign = originalSign == '+' ? '-' : '+';
        final hour = int.tryParse(match.group(2) ?? '');
        if (hour != null && hour <= 14) {
          final etcName = 'Etc/GMT$reversedSign$hour';
          if (tz.timeZoneDatabase.locations.containsKey(etcName)) {
            return etcName;
          }
        }
      }
    }

    return 'UTC';
  }

  NotificationDetails _prayerNotificationDetails() {
    return NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDescription,
        importance: Importance.max,
        priority: Priority.high,
        icon: _smallIconInUse,
        playSound: true,
        enableVibration: true,
        category: AndroidNotificationCategory.reminder,
        visibility: NotificationVisibility.public,
        onlyAlertOnce: true,
      ),
      iOS: const DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      ),
    );
  }

  Future<void> _scheduleWithBestMode({
    required int id,
    required String title,
    required String body,
    required DateTime dateTime,
    required String payload,
  }) async {
    final scheduledAt = tz.TZDateTime.from(dateTime, tz.local);
    final details = _prayerNotificationDetails();
    debugPrint(
      '[Adhan][Notif] schedule try exact id=$id at=$scheduledAt tz=${tz.local.name}',
    );

    try {
      await _plugin.zonedSchedule(
        id,
        title,
        body,
        scheduledAt,
        details,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        payload: payload,
      );
      debugPrint('[Adhan][Notif] scheduled exact id=$id');
      return;
    } on PlatformException catch (error) {
      debugPrint(
        '[Adhan][Notif] exact failed id=$id code=${error.code} message=${error.message}',
      );
      if (!_isExactAlarmError(error)) {
        rethrow;
      }
    }

    debugPrint('[Adhan][Notif] fallback inexact id=$id');
    await _plugin.zonedSchedule(
      id,
      title,
      body,
      scheduledAt,
      details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      payload: payload,
    );
    debugPrint('[Adhan][Notif] scheduled inexact id=$id');
  }

  bool _isExactAlarmError(PlatformException error) {
    final code = error.code.toLowerCase();
    final message = (error.message ?? '').toLowerCase();

    return code.contains('exact_alarms_not_permitted') ||
        code.contains('exact_alarm') ||
        message.contains('exact alarms') ||
        message.contains('exact alarm');
  }

  Future<bool> hasNotificationPermission() async {
    await initialize();
    if (Platform.isAndroid) {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (android == null) {
        return false;
      }
      try {
        return await android.areNotificationsEnabled() ?? false;
      } catch (_) {
        return false;
      }
    }

    if (Platform.isIOS) {
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      final permissions = await ios?.checkPermissions();
      return permissions?.isEnabled ?? false;
    }

    return true;
  }

  Future<bool> requestNotificationPermission() async {
    await initialize();
    if (Platform.isAndroid) {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (android == null) {
        return true;
      }

      try {
        final alreadyEnabled = await android.areNotificationsEnabled() ?? false;
        if (alreadyEnabled) {
          return true;
        }

        final requested = await android.requestNotificationsPermission();
        final afterRequest = await android.areNotificationsEnabled();
        return (requested ?? false) || (afterRequest ?? false);
      } catch (_) {
        return await hasNotificationPermission();
      }
    }

    if (Platform.isIOS) {
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      return await ios?.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          ) ??
          false;
    }

    return true;
  }

  Future<bool> requestExactAlarmPermissionIfSupported() async {
    await initialize();
    if (!Platform.isAndroid) {
      return true;
    }

    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return await android?.requestExactAlarmsPermission() ?? false;
  }

  Future<void> schedulePrayerNotifications({
    required PrayerTimes today,
    PrayerTimes? tomorrow,
  }) async {
    await initialize();
    await _configureLocalTimezone();
    await cancelPrayerNotifications();

    final now = DateTime.now();
    await _scheduleForSingleDay(prayerTimes: today, idOffset: 0, now: now);

    if (tomorrow != null) {
      await _scheduleForSingleDay(
        prayerTimes: tomorrow,
        idOffset: 10,
        now: now,
      );
    }
  }

  Future<void> _scheduleForSingleDay({
    required PrayerTimes prayerTimes,
    required int idOffset,
    required DateTime now,
  }) async {
    _pruneLateRecoveryKeys(now);
    final graceThreshold = now.subtract(_latePrayerRecoveryWindow);
    for (final entry in prayerTimes.mandatoryPrayers.entries) {
      final prayer = entry.key;
      final prayerTime = entry.value;
      if (prayerTime.isBefore(graceThreshold)) {
        continue;
      }

      if (!prayerTime.isAfter(now)) {
        final recoveryKey = _lateRecoveryKey(
          prayer: prayer,
          prayerTime: prayerTime,
        );
        if (_lateRecoveryTriggeredKeys.contains(recoveryKey)) {
          continue;
        }
        _lateRecoveryTriggeredKeys.add(recoveryKey);
      }

      final scheduleAt = prayerTime.isAfter(now)
          ? prayerTime
          : now.add(const Duration(seconds: 3));

      await _scheduleWithBestMode(
        id: _notificationIdBase + idOffset + prayer.index,
        title: 'أذان',
        body: 'حان الآن وقت صلاة ${prayer.notificationArabicName}',
        dateTime: scheduleAt,
        payload: '${prayer.name}_${prayerTime.toIso8601String()}',
      );
    }
  }

  Future<NotificationDiagnostics> fetchDiagnostics() async {
    try {
      await initialize();

      var notificationsEnabled = true;
      var canScheduleExact = false;
      var channelFound = false;
      var channelMutedBySystem = false;
      int? channelImportanceValue;
      if (Platform.isAndroid) {
        final android = _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
        notificationsEnabled =
            await android?.areNotificationsEnabled() ?? false;
        canScheduleExact =
            await android?.canScheduleExactNotifications() ?? false;
        final channels = await android?.getNotificationChannels();
        AndroidNotificationChannel? activeChannel;
        if (channels != null) {
          for (final channel in channels) {
            if (channel.id == _channelId) {
              activeChannel = channel;
              break;
            }
          }
        }
        if (activeChannel != null) {
          channelFound = true;
          channelImportanceValue = activeChannel.importance.value;
          channelMutedBySystem =
              activeChannel.importance == Importance.none ||
              activeChannel.importance == Importance.min;
        }
        if (!notificationsEnabled) {
          channelMutedBySystem = true;
        }
      } else if (Platform.isIOS) {
        final ios = _plugin
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >();
        final perms = await ios?.checkPermissions();
        notificationsEnabled = perms?.isEnabled ?? false;
        canScheduleExact = true;
      }

      final pending = await _plugin.pendingNotificationRequests();

      return NotificationDiagnostics(
        notificationsEnabled: notificationsEnabled,
        canScheduleExact: canScheduleExact,
        pendingCount: pending.length,
        timezoneName: tz.local.name,
        channelId: _channelId,
        channelFound: channelFound,
        channelMutedBySystem: channelMutedBySystem,
        channelImportanceValue: channelImportanceValue,
      );
    } catch (_) {
      // Keep app flow stable even if platform diagnostics fail on some devices.
      return NotificationDiagnostics(
        notificationsEnabled: false,
        canScheduleExact: false,
        pendingCount: 0,
        timezoneName: tz.local.name,
        channelId: _channelId,
        channelFound: false,
        channelMutedBySystem: true,
        channelImportanceValue: null,
      );
    }
  }

  Future<void> cancelPrayerNotifications() async {
    await initialize();
    for (var i = 0; i < 20; i++) {
      await _plugin.cancel(_notificationIdBase + i);
    }
  }

  String _lateRecoveryKey({
    required PrayerName prayer,
    required DateTime prayerTime,
  }) {
    final month = prayerTime.month.toString().padLeft(2, '0');
    final day = prayerTime.day.toString().padLeft(2, '0');
    return '${prayerTime.year}-$month-$day-${prayer.name}';
  }

  void _pruneLateRecoveryKeys(DateTime now) {
    final keepPrefix = '${now.year}-${now.month.toString().padLeft(2, '0')}-';
    _lateRecoveryTriggeredKeys.removeWhere(
      (key) => !key.startsWith(keepPrefix),
    );
  }
}
