import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart' show ChangeNotifier, ThemeMode;
import 'package:geocoding/geocoding.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/prayer_times.dart';
import '../services/prayer_calculation_service.dart';
import '../services/location_service.dart';
import '../services/notification_service.dart';
import '../services/permission_service.dart';
import '../services/prayer_api_service.dart';
import '../utils/date_utils.dart';

class NextPrayerInfo {
  NextPrayerInfo({
    required this.prayer,
    required this.time,
    required this.remaining,
  });

  final PrayerName prayer;
  final DateTime time;
  final Duration remaining;
}

class ScheduledNotificationPreview {
  ScheduledNotificationPreview({
    required this.prayer,
    required this.scheduledAt,
  });

  final PrayerName prayer;
  final DateTime scheduledAt;
}

class AppState extends ChangeNotifier {
  AppState({
    required PermissionService permissionService,
    required LocationService locationService,
    required PrayerApiService prayerApiService,
    required PrayerCalculationService prayerCalculationService,
    required NotificationService notificationService,
    required SharedPreferences prefs,
  }) : _permissionService = permissionService,
       _locationService = locationService,
       _prayerApiService = prayerApiService,
       _prayerCalculationService = prayerCalculationService,
       _notificationService = notificationService,
       _prefs = prefs {
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      _now = DateTime.now();
      notifyListeners();
    });
  }

  static const String _cachePrayerTimesKey = 'cached_prayer_times';
  static const String _methodPrefKey = 'calculation_method';
  static const String _methodMigrationDoneKey = 'calc_method_migrated_v2';
  static const String _notificationsEnabledPrefKey = 'notifications_enabled';
  static const String _locationNamePrefKey = 'location_name';
  static const String _themeModePrefKey = 'theme_mode';
  static const String _notificationOnboardingDonePrefKey =
      'notification_onboarding_done_v1';
  static const String _batteryPromptDonePrefKey = 'battery_prompt_done_v1';
  static const String _exactAlarmPromptDonePrefKey =
      'exact_alarm_prompt_done_v1';
  static const int _defaultCalculationMethod = 3;

  static const Map<int, String> methodOptions = {
    1: 'تونس (أقرب للرزنمة المحلية)',
    3: 'رابطة العالم الإسلامي (MWL)',
    2: 'الجمعية الإسلامية لأمريكا الشمالية (ISNA)',
    5: 'الهيئة المصرية العامة للمساحة',
    12: 'جامعة العلوم الإسلامية - كراتشي',
  };

  final PermissionService _permissionService;
  final LocationService _locationService;
  final PrayerApiService _prayerApiService;
  final PrayerCalculationService _prayerCalculationService;
  final NotificationService _notificationService;
  final SharedPreferences _prefs;

  Timer? _ticker;
  DateTime _now = DateTime.now();

  bool _isInitializing = true;
  bool _isLoading = false;
  bool _startupPermissionFlowInProgress = false;
  int _startupLocationRequestAttempts = 0;
  int _startupNotificationRequestAttempts = 0;

  String? _errorMessage;
  AppPermissionStatus _locationPermissionStatus = AppPermissionStatus.denied;
  bool _notificationPermissionGranted = false;
  bool _notificationOnboardingDone = false;
  bool _notificationsEnabled = true;
  bool _batteryOptimizationIgnored = true;
  bool _exactAlarmEnabled = true;
  int _pendingNotificationsCount = 0;
  String _notificationTimezoneName = '';
  String _notificationChannelId = '';
  bool _notificationChannelFound = false;
  bool _notificationChannelMutedBySystem = false;
  int? _notificationChannelImportanceValue;
  DateTime? _notificationDiagnosticsUpdatedAt;
  int _calculationMethod = _defaultCalculationMethod;
  String? _locationName;
  ThemeMode _themeMode = ThemeMode.system;
  PrayerTimes? _prayerTimes;
  Future<void>? _rescheduleInFlight;

  bool get isInitializing => _isInitializing;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  DateTime get now => _now;
  PrayerTimes? get prayerTimes => _prayerTimes;
  int get calculationMethod => _calculationMethod;
  bool get notificationsEnabled => _notificationsEnabled;
  bool get batteryOptimizationIgnored => _batteryOptimizationIgnored;
  bool get exactAlarmEnabled => _exactAlarmEnabled;
  int get pendingNotificationsCount => _pendingNotificationsCount;
  String get notificationTimezoneName => _notificationTimezoneName;
  String get notificationChannelId => _notificationChannelId;
  bool get notificationChannelFound => _notificationChannelFound;
  bool get notificationChannelMutedBySystem =>
      _notificationChannelMutedBySystem;
  int? get notificationChannelImportanceValue =>
      _notificationChannelImportanceValue;
  DateTime? get notificationDiagnosticsUpdatedAt =>
      _notificationDiagnosticsUpdatedAt;
  bool get notificationPermissionGranted => _notificationPermissionGranted;
  AppPermissionStatus get locationPermissionStatus => _locationPermissionStatus;
  ThemeMode get themeMode => _themeMode;
  String get calculationMethodLabel =>
      methodOptions[_calculationMethod] ?? 'رابطة العالم الإسلامي (MWL)';

  ScheduledNotificationPreview? get nextScheduledNotificationPreview {
    final data = _prayerTimes;
    if (data == null) {
      return null;
    }

    final graceThreshold = _now.subtract(const Duration(minutes: 2));
    for (final entry in data.mandatoryPrayers.entries) {
      final prayerTime = entry.value;
      if (prayerTime.isBefore(graceThreshold)) {
        continue;
      }

      final scheduleAt = prayerTime.isAfter(_now)
          ? prayerTime
          : _now.add(const Duration(seconds: 3));
      return ScheduledNotificationPreview(
        prayer: entry.key,
        scheduledAt: scheduleAt,
      );
    }

    try {
      final tomorrowDate = DateTime(
        data.date.year,
        data.date.month,
        data.date.day + 1,
      );
      final tomorrowRaw = _prayerCalculationService.calculateForDate(
        date: tomorrowDate,
        latitude: data.latitude,
        longitude: data.longitude,
        method: data.method,
      );
      final tomorrow = _applyLocalCalibrationIfNeeded(tomorrowRaw);
      final first = tomorrow.mandatoryPrayers.entries.first;
      return ScheduledNotificationPreview(
        prayer: first.key,
        scheduledAt: first.value,
      );
    } catch (_) {
      return null;
    }
  }

  bool get isLocationGranted =>
      _locationPermissionStatus == AppPermissionStatus.granted ||
      _locationPermissionStatus == AppPermissionStatus.serviceDisabled;

  bool get isOnboardingComplete =>
      isLocationGranted &&
      (_notificationPermissionGranted || _notificationOnboardingDone);

  String get locationLabel {
    final name = _locationName;
    if (name == null || name.trim().isEmpty) {
      return 'الموقع غير متاح';
    }
    return name;
  }

  NextPrayerInfo? get nextPrayerInfo {
    final data = _prayerTimes;
    if (data == null) {
      return null;
    }

    for (final entry in data.mandatoryPrayers.entries) {
      if (entry.value.isAfter(_now)) {
        return NextPrayerInfo(
          prayer: entry.key,
          time: entry.value,
          remaining: entry.value.difference(_now),
        );
      }
    }

    return null;
  }

  Future<void> initialize() async {
    final start = DateTime.now();
    const minSplashDuration = Duration(seconds: 5);
    const startupGuardTimeout = Duration(seconds: 6);

    try {
      await _migrateLegacyDefaultMethod().timeout(startupGuardTimeout);
      _calculationMethod =
          _prefs.getInt(_methodPrefKey) ?? _defaultCalculationMethod;
      _notificationsEnabled =
          _prefs.getBool(_notificationsEnabledPrefKey) ?? true;
      _notificationOnboardingDone =
          _prefs.getBool(_notificationOnboardingDonePrefKey) ?? false;
      _locationName = _prefs.getString(_locationNamePrefKey);
      _themeMode = _themeModeFromString(_prefs.getString(_themeModePrefKey));
      _prayerTimes = _readCachedPrayerTimes();

      await refreshPermissionsFromSystem(
        notify: false,
      ).timeout(startupGuardTimeout);

      if (_notificationPermissionGranted) {
        _notificationOnboardingDone = true;
        await _prefs.setBool(_notificationOnboardingDonePrefKey, true);
      }

      if (isLocationGranted) {
        // Never block splash exit on slow device services.
        unawaited(_warmupRefreshTimingsInBackground());
      }
    } catch (_) {
      _errorMessage = 'تعذر تهيئة التطبيق. يرجى إعادة المحاولة.';
    } finally {
      final elapsed = DateTime.now().difference(start);
      final remaining = minSplashDuration - elapsed;
      if (remaining > Duration.zero) {
        await Future<void>.delayed(remaining);
      }

      _isInitializing = false;
      notifyListeners();
    }
  }

  Future<void> _warmupRefreshTimingsInBackground() async {
    try {
      await refreshTimings().timeout(const Duration(seconds: 25));
    } catch (_) {
      // Keep startup resilient even if platform services are slow.
    }
  }

  Future<void> requestStartupPermissionsIfNeeded() async {
    if (_startupPermissionFlowInProgress) {
      return;
    }

    _startupPermissionFlowInProgress = true;
    try {
      await refreshPermissionsFromSystem(notify: false);

      final shouldRequestLocation =
          _locationPermissionStatus == AppPermissionStatus.denied &&
          _startupLocationRequestAttempts < 1;
      if (shouldRequestLocation) {
        _startupLocationRequestAttempts++;
        await requestLocationPermission(chainNotification: true);
        return;
      }

      await refreshPermissionsFromSystem(notify: false);

      final canAttemptNotification =
          _locationPermissionStatus != AppPermissionStatus.denied;
      final shouldRequestNotification =
          canAttemptNotification &&
          !_notificationPermissionGranted &&
          _startupNotificationRequestAttempts < 3;

      if (shouldRequestNotification) {
        _startupNotificationRequestAttempts++;
        await Future<void>.delayed(const Duration(milliseconds: 450));
        await requestNotificationPermission();
        return;
      }

      if (isLocationGranted) {
        await ensureFreshForToday();
      }
    } finally {
      _startupPermissionFlowInProgress = false;
    }
  }

  Future<void> ensureFreshForToday() async {
    if (!isLocationGranted) {
      return;
    }

    final shouldRefetch =
        _prayerTimes == null ||
        !AppDateUtils.isSameDay(_prayerTimes!.date, DateTime.now()) ||
        _prayerTimes!.method != _calculationMethod;

    if (shouldRefetch) {
      await refreshTimings();
    } else {
      await _rescheduleNotificationsIfNeeded();
    }
  }

  Future<void> requestLocationPermission({
    bool chainNotification = true,
  }) async {
    _locationPermissionStatus = await _permissionService
        .requestLocationPermission();
    notifyListeners();

    if (_locationPermissionStatus == AppPermissionStatus.granted) {
      await refreshTimings();
    }

    final locationPermissionAccepted =
        _locationPermissionStatus == AppPermissionStatus.granted ||
        _locationPermissionStatus == AppPermissionStatus.serviceDisabled;

    if (chainNotification &&
        locationPermissionAccepted &&
        !_notificationPermissionGranted) {
      await Future<void>.delayed(const Duration(milliseconds: 400));
      await requestNotificationPermission();
    }
  }

  Future<void> requestNotificationPermission() async {
    try {
      final requested = await _permissionService.requestNotificationPermission(
        _notificationService,
      );

      await refreshPermissionsFromSystem(notify: false);
      if (!_notificationPermissionGranted) {
        await _stabilizeNotificationPermissionStatus();
      }
      _notificationPermissionGranted =
          _notificationPermissionGranted || requested;
      if (_notificationPermissionGranted) {
        _notificationOnboardingDone = true;
        await _prefs.setBool(_notificationOnboardingDonePrefKey, true);
      }
      notifyListeners();

      if (_notificationPermissionGranted) {
        await _rescheduleNotificationsIfNeeded();
      }
    } catch (_) {
      // One more safe refresh to avoid blocking onboarding flow on device quirks.
      await refreshPermissionsFromSystem();
    }
  }

  Future<void> openAppSettings() => _permissionService.openAppSettingsPage();

  Future<void> openLocationSettings() =>
      _permissionService.openLocationSettingsPage();

  Future<void> refreshPermissionsFromSystem({bool notify = true}) async {
    try {
      _locationPermissionStatus = await _permissionService
          .checkLocationPermission()
          .timeout(const Duration(seconds: 4));
    } catch (_) {}

    var checkedNotificationPermission = false;
    try {
      checkedNotificationPermission = await _permissionService
          .checkNotificationPermission(_notificationService)
          .timeout(const Duration(seconds: 4));
    } catch (_) {}

    try {
      _batteryOptimizationIgnored = await _permissionService
          .isIgnoringBatteryOptimizations()
          .timeout(const Duration(seconds: 4));
    } catch (_) {}

    try {
      final diagnostics = await _notificationService.fetchDiagnostics().timeout(
        const Duration(seconds: 4),
      );
      _notificationPermissionGranted =
          checkedNotificationPermission || diagnostics.notificationsEnabled;
      if (_notificationPermissionGranted && !_notificationOnboardingDone) {
        _notificationOnboardingDone = true;
        await _prefs.setBool(_notificationOnboardingDonePrefKey, true);
      }
      _exactAlarmEnabled = diagnostics.canScheduleExact;
      _pendingNotificationsCount = diagnostics.pendingCount;
      _notificationTimezoneName = diagnostics.timezoneName;
      _notificationChannelId = diagnostics.channelId;
      _notificationChannelFound = diagnostics.channelFound;
      _notificationChannelMutedBySystem = diagnostics.channelMutedBySystem;
      _notificationChannelImportanceValue = diagnostics.channelImportanceValue;
      _notificationDiagnosticsUpdatedAt = DateTime.now();
    } catch (_) {
      _notificationPermissionGranted = checkedNotificationPermission;
      if (_notificationPermissionGranted && !_notificationOnboardingDone) {
        _notificationOnboardingDone = true;
        await _prefs.setBool(_notificationOnboardingDonePrefKey, true);
      }
      _notificationChannelId = '';
      _notificationChannelFound = false;
      _notificationChannelMutedBySystem = false;
      _notificationChannelImportanceValue = null;
    }

    if (notify) {
      notifyListeners();
    }
  }

  Future<void> _stabilizeNotificationPermissionStatus() async {
    for (var attempt = 0; attempt < 3; attempt++) {
      if (_notificationPermissionGranted) {
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 350));
      await refreshPermissionsFromSystem(notify: false);
    }
  }

  Future<void> completeNotificationOnboardingStep() async {
    if (_notificationOnboardingDone) {
      return;
    }

    _notificationOnboardingDone = true;
    await _prefs.setBool(_notificationOnboardingDonePrefKey, true);
    notifyListeners();
  }

  Future<void> refreshTimings() async {
    if (!isLocationGranted) {
      return;
    }

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    double? latitude;
    double? longitude;

    try {
      final position = await _locationService.getCurrentPosition();
      latitude = position.latitude;
      longitude = position.longitude;
    } on LocationException catch (error) {
      final refreshed = await _refreshOfflineFromCachedLocation();
      if (refreshed) {
        _errorMessage =
            '${error.message}\nتم استخدام آخر موقع محفوظ لحساب المواقيت.';
      } else {
        _setErrorWithCacheFallback(error.message);
      }
    } catch (_) {
      final refreshed = await _refreshOfflineFromCachedLocation();
      if (!refreshed) {
        _setErrorWithCacheFallback('حدث خطأ أثناء تحديد الموقع الحالي.');
      }
    }

    if (latitude != null && longitude != null) {
      List<Placemark>? placemarks;
      try {
        await setLocaleIdentifier('en_US');
        placemarks = await placemarkFromCoordinates(latitude, longitude);
      } catch (_) {
        placemarks = null;
      }

      await _syncAutoCalculationMethod(
        placemarks,
        latitude: latitude,
        longitude: longitude,
      );

      try {
        final apiResult = await _prayerApiService.fetchToday(
          latitude: latitude,
          longitude: longitude,
          method: _calculationMethod,
        );
        final fresh = _applyLocalCalibrationIfNeeded(apiResult);
        await _persistPrayerTimes(fresh);
        await _updateLocationName(latitude, longitude, placemarks: placemarks);
        await _rescheduleNotificationsIfNeeded();
      } on PrayerApiException {
        final offline = _calculateOfflineTimings(latitude, longitude);
        await _persistPrayerTimes(offline);
        await _updateLocationName(latitude, longitude, placemarks: placemarks);
        await _rescheduleNotificationsIfNeeded();
        _errorMessage = 'لا يوجد اتصال بالإنترنت. تم حساب المواقيت محليًا.';
      } catch (_) {
        final offline = _calculateOfflineTimings(latitude, longitude);
        await _persistPrayerTimes(offline);
        await _updateLocationName(latitude, longitude, placemarks: placemarks);
        await _rescheduleNotificationsIfNeeded();
        _errorMessage = 'تم حساب المواقيت محليًا بسبب تعذّر الوصول إلى الخدمة.';
      }
    }

    _isLoading = false;
    notifyListeners();
  }

  PrayerTimes _calculateOfflineTimings(double latitude, double longitude) {
    final calculated = _prayerCalculationService.calculateForDate(
      date: DateTime.now(),
      latitude: latitude,
      longitude: longitude,
      method: _calculationMethod,
    );
    return _applyLocalCalibrationIfNeeded(calculated);
  }

  Future<void> _persistPrayerTimes(PrayerTimes data) async {
    _prayerTimes = data;
    await _prefs.setString(_cachePrayerTimesKey, jsonEncode(data.toJson()));
  }

  Future<bool> _refreshOfflineFromCachedLocation() async {
    final cached = _prayerTimes;
    if (cached == null) {
      return false;
    }

    try {
      final offline = _calculateOfflineTimings(
        cached.latitude,
        cached.longitude,
      );
      await _persistPrayerTimes(offline);
      await _rescheduleNotificationsIfNeeded();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _migrateLegacyDefaultMethod() async {
    final migrated = _prefs.getBool(_methodMigrationDoneKey) ?? false;
    if (migrated) {
      return;
    }

    final storedMethod = _prefs.getInt(_methodPrefKey);
    if (storedMethod == null || storedMethod == 2) {
      await _prefs.setInt(_methodPrefKey, _defaultCalculationMethod);
    }

    await _prefs.setBool(_methodMigrationDoneKey, true);
  }

  Future<void> _syncAutoCalculationMethod(
    List<Placemark>? placemarks, {
    double? latitude,
    double? longitude,
  }) async {
    var countryCode = _extractCountryCode(placemarks);
    if (countryCode == null &&
        latitude != null &&
        longitude != null &&
        _isLikelyTunisia(latitude, longitude)) {
      countryCode = 'TN';
    }

    final nextMethod = _methodByCountryCode(countryCode);

    if (nextMethod == _calculationMethod) {
      return;
    }

    _calculationMethod = nextMethod;
    await _prefs.setInt(_methodPrefKey, nextMethod);
  }

  String? _extractCountryCode(List<Placemark>? placemarks) {
    if (placemarks == null || placemarks.isEmpty) {
      return null;
    }

    final code = placemarks.first.isoCountryCode?.trim().toUpperCase();
    if (code == null || code.isEmpty) {
      return null;
    }
    return code;
  }

  int _methodByCountryCode(String? countryCode) {
    const map = <String, int>{
      'TN': 1,
      'DZ': 3,
      'MA': 3,
      'LY': 3,
      'EG': 5,
      'PK': 12,
      'IN': 12,
      'BD': 12,
    };
    return map[countryCode] ?? _defaultCalculationMethod;
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (mode == _themeMode) {
      return;
    }

    _themeMode = mode;
    await _prefs.setString(_themeModePrefKey, _themeModeToString(mode));
    notifyListeners();
  }

  Future<void> setNotificationsEnabled(bool value) async {
    _notificationsEnabled = value;
    await _prefs.setBool(_notificationsEnabledPrefKey, value);

    if (!value) {
      await _notificationService.cancelPrayerNotifications();
      notifyListeners();
      return;
    }

    if (!_notificationPermissionGranted) {
      await requestNotificationPermission();
      return;
    }

    await _rescheduleNotificationsIfNeeded();
    notifyListeners();
  }

  Future<void> _rescheduleNotificationsIfNeeded() async {
    final inFlight = _rescheduleInFlight;
    if (inFlight != null) {
      await inFlight;
      return;
    }

    final run = _rescheduleNotificationsIfNeededInternal();
    _rescheduleInFlight = run;
    try {
      await run;
    } finally {
      if (identical(_rescheduleInFlight, run)) {
        _rescheduleInFlight = null;
      }
    }
  }

  Future<void> _rescheduleNotificationsIfNeededInternal() async {
    if (!_notificationsEnabled) {
      return;
    }

    if (!_notificationPermissionGranted) {
      return;
    }

    final data = _prayerTimes;
    if (data == null) {
      return;
    }

    final tomorrowDate = DateTime(
      data.date.year,
      data.date.month,
      data.date.day + 1,
    );
    final tomorrowRaw = _prayerCalculationService.calculateForDate(
      date: tomorrowDate,
      latitude: data.latitude,
      longitude: data.longitude,
      method: data.method,
    );
    final tomorrow = _applyLocalCalibrationIfNeeded(tomorrowRaw);

    await _notificationService.schedulePrayerNotifications(
      today: data,
      tomorrow: tomorrow,
    );
    await refreshPermissionsFromSystem();
  }

  Future<void> refreshNotificationDiagnostics() async {
    await refreshPermissionsFromSystem();
  }

  PrayerTimes _applyLocalCalibrationIfNeeded(PrayerTimes input) {
    // أقرب للرزنمة المحلية في تونس: طريقة 1 + هامش محلي خفيف.
    if (input.method != 1 ||
        !_isLikelyTunisia(input.latitude, input.longitude)) {
      return input;
    }

    return PrayerTimes(
      date: input.date,
      latitude: input.latitude,
      longitude: input.longitude,
      method: input.method,
      fajr: input.fajr,
      sunrise: input.sunrise,
      dhuhr: input.dhuhr.add(const Duration(minutes: 7)),
      asr: input.asr,
      maghrib: input.maghrib.add(const Duration(minutes: 2)),
      isha: input.isha,
      hijriDate: input.hijriDate,
    );
  }

  bool _isLikelyTunisia(double latitude, double longitude) {
    return latitude >= 30.0 &&
        latitude <= 38.5 &&
        longitude >= 7.0 &&
        longitude <= 12.5;
  }

  Future<String> requestExactAlarmPermissionForAndroid() async {
    try {
      await _notificationService.requestExactAlarmPermissionIfSupported();
      final diagnostics = await _notificationService.fetchDiagnostics();
      _exactAlarmEnabled = diagnostics.canScheduleExact;
      await _prefs.setBool(_exactAlarmPromptDonePrefKey, true);
      notifyListeners();
      if (_exactAlarmEnabled) {
        return 'تم تفعيل Exact Alarm بنجاح.';
      }

      await _permissionService.openExactAlarmSettingsPage();
      return 'فتحت إعدادات Exact Alarm. فعّلها يدويًا ثم ارجع للتطبيق.';
    } catch (error) {
      return 'تعذّر تفعيل Exact Alarm: $error';
    }
  }

  Future<String> requestBatteryOptimizationExemption() async {
    try {
      await _permissionService.requestIgnoreBatteryOptimizations();
      _batteryOptimizationIgnored = await _permissionService
          .isIgnoringBatteryOptimizations();
      await _prefs.setBool(_batteryPromptDonePrefKey, true);
      notifyListeners();
      return _batteryOptimizationIgnored
          ? 'تم تعطيل تقييد البطارية للتطبيق.'
          : 'لم يتم تعطيل تقييد البطارية بعد. فعّلها يدويًا من الإعدادات.';
    } catch (error) {
      return 'تعذر فتح إعدادات البطارية: $error';
    }
  }

  Future<void> openBatteryOptimizationSettings() async {
    await _permissionService.openBatteryOptimizationSettingsPage();
  }

  Future<void> _updateLocationName(
    double latitude,
    double longitude, {
    List<Placemark>? placemarks,
  }) async {
    try {
      final places =
          placemarks ?? await _reverseGeocodeArabic(latitude, longitude);
      final name = _extractBestPlaceName(places);
      if (name == null || name.trim().isEmpty) {
        return;
      }

      _locationName = name;
      await _prefs.setString(_locationNamePrefKey, name);
    } catch (_) {
      // تجاهل أخطاء التحويل إلى اسم مكان حتى لا تؤثر على عرض المواقيت.
    }
  }

  Future<List<Placemark>> _reverseGeocodeArabic(
    double latitude,
    double longitude,
  ) async {
    await setLocaleIdentifier('ar_TN');
    return placemarkFromCoordinates(latitude, longitude);
  }

  String? _extractBestPlaceName(List<Placemark> placemarks) {
    if (placemarks.isEmpty) {
      return null;
    }

    final mark = placemarks.first;
    final rawParts = <String?>[
      mark.locality,
      mark.subAdministrativeArea,
      mark.administrativeArea,
      mark.country,
    ];

    final parts = <String>[];
    for (final value in rawParts) {
      final text = value?.trim();
      if (text == null || text.isEmpty) {
        continue;
      }
      if (!parts.contains(text)) {
        parts.add(text);
      }
    }

    if (parts.isEmpty) {
      return null;
    }
    if (parts.length == 1) {
      return parts.first;
    }
    return '${parts[0]}، ${parts[1]}';
  }

  ThemeMode _themeModeFromString(String? value) {
    switch (value) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  String _themeModeToString(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'light';
      case ThemeMode.dark:
        return 'dark';
      case ThemeMode.system:
        return 'system';
    }
  }

  PrayerTimes? _readCachedPrayerTimes() {
    final cachedRaw = _prefs.getString(_cachePrayerTimesKey);
    if (cachedRaw == null || cachedRaw.isEmpty) {
      return null;
    }

    try {
      final decoded = jsonDecode(cachedRaw);
      if (decoded is Map<String, dynamic>) {
        return PrayerTimes.fromJson(decoded);
      }

      if (decoded is Map) {
        final map = decoded.map(
          (key, value) => MapEntry(key.toString(), value),
        );
        return PrayerTimes.fromJson(map);
      }
    } catch (_) {
      return null;
    }

    return null;
  }

  void _setErrorWithCacheFallback(String message) {
    if (_prayerTimes != null) {
      _errorMessage = '$message\nيتم عرض آخر بيانات محفوظة مؤقتًا.';
    } else {
      _errorMessage = message;
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _prayerApiService.dispose();
    super.dispose();
  }
}
