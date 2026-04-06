import 'package:intl/intl.dart';

class AppDateUtils {
  static const List<String> _tunisianMonths = [
    'جانفي',
    'فيفري',
    'مارس',
    'أفريل',
    'ماي',
    'جوان',
    'جويلية',
    'أوت',
    'سبتمبر',
    'أكتوبر',
    'نوفمبر',
    'ديسمبر',
  ];

  static const List<String> _arabicWeekdays = [
    'الاثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
    'السبت',
    'الأحد',
  ];

  static String formatHeaderDate(DateTime date) {
    final weekday = _arabicWeekdays[date.weekday - 1];
    final month = _tunisianMonths[date.month - 1];
    final value = '$weekday، ${date.day} $month ${date.year}';
    return toWesternDigits(value);
  }

  static String formatAppBarDate(DateTime date) {
    final weekday = _arabicWeekdays[date.weekday - 1];
    final month = _tunisianMonths[date.month - 1];
    final value = '$weekday، ${date.day} $month';
    return toWesternDigits(value);
  }

  static String formatTime(DateTime date) {
    final value = DateFormat('HH:mm').format(date);
    return toWesternDigits(value);
  }

  static String formatCountdown(Duration duration) {
    var seconds = duration.inSeconds;
    if (seconds < 0) {
      seconds = 0;
    }

    final hours = (seconds ~/ 3600).toString().padLeft(2, '0');
    final minutes = ((seconds % 3600) ~/ 60).toString().padLeft(2, '0');
    final secs = (seconds % 60).toString().padLeft(2, '0');
    return toWesternDigits('$hours:$minutes:$secs');
  }

  static bool isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  static String toWesternDigits(String input) {
    const arabicIndic = '٠١٢٣٤٥٦٧٨٩';
    const easternArabic = '۰۱۲۳۴۵۶۷۸۹';

    var result = input;
    for (var i = 0; i < 10; i++) {
      result = result.replaceAll(arabicIndic[i], i.toString());
      result = result.replaceAll(easternArabic[i], i.toString());
    }
    return result;
  }
}
