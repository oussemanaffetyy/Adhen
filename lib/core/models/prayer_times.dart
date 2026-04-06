import 'package:intl/intl.dart';

enum PrayerName { fajr, sunrise, dhuhr, asr, maghrib, isha }

extension PrayerNameX on PrayerName {
  String get apiKey {
    switch (this) {
      case PrayerName.fajr:
        return 'Fajr';
      case PrayerName.sunrise:
        return 'Sunrise';
      case PrayerName.dhuhr:
        return 'Dhuhr';
      case PrayerName.asr:
        return 'Asr';
      case PrayerName.maghrib:
        return 'Maghrib';
      case PrayerName.isha:
        return 'Isha';
    }
  }

  String get label {
    switch (this) {
      case PrayerName.fajr:
        return 'الفجر';
      case PrayerName.sunrise:
        return 'الشروق';
      case PrayerName.dhuhr:
        return 'الظهر';
      case PrayerName.asr:
        return 'العصر';
      case PrayerName.maghrib:
        return 'المغرب';
      case PrayerName.isha:
        return 'العشاء';
    }
  }

  String get notificationArabicName {
    switch (this) {
      case PrayerName.fajr:
        return 'الفجر';
      case PrayerName.sunrise:
        return 'الشروق';
      case PrayerName.dhuhr:
        return 'الظهر';
      case PrayerName.asr:
        return 'العصر';
      case PrayerName.maghrib:
        return 'المغرب';
      case PrayerName.isha:
        return 'العشاء';
    }
  }
}

class PrayerTimes {
  PrayerTimes({
    required this.date,
    required this.latitude,
    required this.longitude,
    required this.method,
    required this.fajr,
    required this.dhuhr,
    required this.asr,
    required this.maghrib,
    required this.isha,
    this.sunrise,
    this.hijriDate,
  });

  final DateTime date;
  final double latitude;
  final double longitude;
  final int method;
  final DateTime fajr;
  final DateTime? sunrise;
  final DateTime dhuhr;
  final DateTime asr;
  final DateTime maghrib;
  final DateTime isha;
  final String? hijriDate;

  Map<PrayerName, DateTime> get mandatoryPrayers {
    return {
      PrayerName.fajr: fajr,
      PrayerName.dhuhr: dhuhr,
      PrayerName.asr: asr,
      PrayerName.maghrib: maghrib,
      PrayerName.isha: isha,
    };
  }

  Map<PrayerName, DateTime> get displayPrayers {
    return {
      PrayerName.fajr: fajr,
      if (sunrise != null) PrayerName.sunrise: sunrise!,
      PrayerName.dhuhr: dhuhr,
      PrayerName.asr: asr,
      PrayerName.maghrib: maghrib,
      PrayerName.isha: isha,
    };
  }

  DateTime timeFor(PrayerName prayer) {
    switch (prayer) {
      case PrayerName.fajr:
        return fajr;
      case PrayerName.sunrise:
        return sunrise ?? fajr;
      case PrayerName.dhuhr:
        return dhuhr;
      case PrayerName.asr:
        return asr;
      case PrayerName.maghrib:
        return maghrib;
      case PrayerName.isha:
        return isha;
    }
  }

  factory PrayerTimes.fromApi(
    Map<String, dynamic> response, {
    required double latitude,
    required double longitude,
    required int method,
  }) {
    final data = _asMap(response['data']);
    final timings = _asMap(data['timings']);

    final dateData = _asMap(data['date']);
    final gregorian = _asMap(dateData['gregorian']);
    final hijri = _asMap(dateData['hijri']);

    final gregorianDateRaw = gregorian['date']?.toString();
    DateTime date;
    try {
      date = gregorianDateRaw == null
          ? DateTime.now()
          : DateFormat('dd-MM-yyyy').parseStrict(gregorianDateRaw);
    } catch (_) {
      date = DateTime.now();
    }

    return PrayerTimes(
      date: DateTime(date.year, date.month, date.day),
      latitude: latitude,
      longitude: longitude,
      method: method,
      fajr: _parsePrayerTime(timings['Fajr']?.toString(), date),
      sunrise: timings['Sunrise'] == null
          ? null
          : _parsePrayerTime(timings['Sunrise']?.toString(), date),
      dhuhr: _parsePrayerTime(timings['Dhuhr']?.toString(), date),
      asr: _parsePrayerTime(timings['Asr']?.toString(), date),
      maghrib: _parsePrayerTime(timings['Maghrib']?.toString(), date),
      isha: _parsePrayerTime(timings['Isha']?.toString(), date),
      hijriDate: hijri['date']?.toString(),
    );
  }

  factory PrayerTimes.fromJson(Map<String, dynamic> json) {
    return PrayerTimes(
      date: DateTime.parse(json['date'] as String),
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
      method: json['method'] as int,
      fajr: DateTime.parse(json['fajr'] as String),
      sunrise: json['sunrise'] == null
          ? null
          : DateTime.parse(json['sunrise'] as String),
      dhuhr: DateTime.parse(json['dhuhr'] as String),
      asr: DateTime.parse(json['asr'] as String),
      maghrib: DateTime.parse(json['maghrib'] as String),
      isha: DateTime.parse(json['isha'] as String),
      hijriDate: json['hijriDate'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'date': date.toIso8601String(),
      'latitude': latitude,
      'longitude': longitude,
      'method': method,
      'fajr': fajr.toIso8601String(),
      'sunrise': sunrise?.toIso8601String(),
      'dhuhr': dhuhr.toIso8601String(),
      'asr': asr.toIso8601String(),
      'maghrib': maghrib.toIso8601String(),
      'isha': isha.toIso8601String(),
      'hijriDate': hijriDate,
    };
  }

  static DateTime _parsePrayerTime(String? rawTime, DateTime date) {
    if (rawTime == null || rawTime.isEmpty) {
      throw const FormatException('وقت الصلاة غير موجود في استجابة الخدمة.');
    }

    final match = RegExp(r'(\d{1,2}):(\d{2})').firstMatch(rawTime);
    if (match == null) {
      throw FormatException('صيغة وقت الصلاة غير صالحة: $rawTime');
    }

    final hour = int.parse(match.group(1)!);
    final minute = int.parse(match.group(2)!);
    return DateTime(date.year, date.month, date.day, hour, minute);
  }

  static Map<String, dynamic> _asMap(dynamic value) {
    if (value is Map<String, dynamic>) {
      return value;
    }
    if (value is Map) {
      return value.map((key, dynamic val) => MapEntry(key.toString(), val));
    }
    return <String, dynamic>{};
  }
}
