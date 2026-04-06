import 'package:adhan/adhan.dart' as adhan;

import '../models/prayer_times.dart';

class PrayerCalculationService {
  PrayerTimes calculateForDate({
    required DateTime date,
    required double latitude,
    required double longitude,
    required int method,
  }) {
    final coordinates = adhan.Coordinates(latitude, longitude, validate: true);
    final params = _paramsForMethod(method);
    final components = adhan.DateComponents(date.year, date.month, date.day);
    final times = adhan.PrayerTimes(coordinates, components, params);

    return PrayerTimes(
      date: DateTime(date.year, date.month, date.day),
      latitude: latitude,
      longitude: longitude,
      method: method,
      fajr: times.fajr,
      sunrise: times.sunrise,
      dhuhr: times.dhuhr,
      asr: times.asr,
      maghrib: times.maghrib,
      isha: times.isha,
    );
  }

  adhan.CalculationParameters _paramsForMethod(int method) {
    switch (method) {
      case 1:
        return adhan.CalculationMethod.karachi.getParameters();
      case 2:
        return adhan.CalculationMethod.north_america.getParameters();
      case 3:
        return adhan.CalculationMethod.muslim_world_league.getParameters();
      case 5:
        return adhan.CalculationMethod.egyptian.getParameters();
      case 12:
        return adhan.CalculationMethod.karachi.getParameters();
      default:
        return adhan.CalculationMethod.muslim_world_league.getParameters();
    }
  }
}
