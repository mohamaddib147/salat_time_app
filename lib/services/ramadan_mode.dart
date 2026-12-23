import 'package:hijri/hijri_calendar.dart';

enum RamadanMode {
  auto,
  always,
  off;

  static RamadanMode fromPreference(String? value) =>
      values.where((mode) => mode.name == value).firstOrNull ?? auto;

  bool isActive(int? day) => this == always || (this == auto && day != null);
}

int? ramadanDay(DateTime date) {
  final hijri = HijriCalendar.fromDate(date);
  return hijri.hMonth == 9 ? hijri.hDay : null;
}

({DateTime? suhoorEnds, DateTime? iftar}) ramadanCountdownTargets(
  DateTime now,
  Iterable<Map<String, DateTime>> days,
) {
  DateTime? next(String prayer) {
    DateTime? upcoming;
    for (final day in days) {
      final time = day[prayer];
      if (time != null &&
          time.isAfter(now) &&
          (upcoming == null || time.isBefore(upcoming))) {
        upcoming = time;
      }
    }
    return upcoming;
  }

  return (suhoorEnds: next('Fajr'), iftar: next('Maghrib'));
}
