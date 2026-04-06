import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/prayer_times.dart';

class PrayerApiException implements Exception {
  PrayerApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

class PrayerApiService {
  PrayerApiService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Future<PrayerTimes> fetchToday({
    required double latitude,
    required double longitude,
    required int method,
    DateTime? date,
  }) async {
    final timestamp = ((date ?? DateTime.now()).millisecondsSinceEpoch / 1000)
        .floor()
        .toString();

    final uri = Uri.https('api.aladhan.com', '/v1/timings/$timestamp', {
      'latitude': latitude.toString(),
      'longitude': longitude.toString(),
      'method': method.toString(),
    });

    http.Response response;
    try {
      response = await _client.get(uri).timeout(const Duration(seconds: 12));
    } catch (_) {
      throw PrayerApiException(
        'تعذّر الاتصال بالخدمة. يرجى التحقّق من الإنترنت ثم المحاولة مجدّدًا.',
      );
    }

    if (response.statusCode != 200) {
      throw PrayerApiException(
        'حدث خطأ من الخادم (${response.statusCode}). يرجى المحاولة لاحقًا.',
      );
    }

    dynamic decoded;
    try {
      decoded = jsonDecode(response.body);
    } catch (_) {
      throw PrayerApiException('تعذّر قراءة استجابة الخدمة.');
    }

    if (decoded is! Map<String, dynamic>) {
      throw PrayerApiException('تنسيق البيانات المستلمة غير صالح.');
    }

    final code = decoded['code'];
    if (code is int && code != 200) {
      final status = decoded['status']?.toString() ?? 'غير معروف';
      throw PrayerApiException('حالة الخدمة: $status');
    }

    try {
      return PrayerTimes.fromApi(
        decoded,
        latitude: latitude,
        longitude: longitude,
        method: method,
      );
    } catch (_) {
      throw PrayerApiException('تعذّر استخراج مواقيت الصلاة من البيانات.');
    }
  }

  void dispose() => _client.close();
}
