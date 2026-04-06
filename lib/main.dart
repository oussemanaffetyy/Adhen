import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/services/prayer_calculation_service.dart';
import 'core/services/location_service.dart';
import 'core/services/notification_service.dart';
import 'core/services/permission_service.dart';
import 'core/services/prayer_api_service.dart';
import 'core/state/app_state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await initializeDateFormatting('ar');
  } catch (_) {
    // Continue app startup even if locale data initialization fails.
  }

  final prefs = await SharedPreferences.getInstance();
  final notificationService = NotificationService();

  final appState = AppState(
    permissionService: PermissionService(),
    locationService: LocationService(),
    prayerApiService: PrayerApiService(),
    prayerCalculationService: PrayerCalculationService(),
    notificationService: notificationService,
    prefs: prefs,
  );

  runApp(AdhanApp(appState: appState));
  unawaited(appState.initialize());
}
