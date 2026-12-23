import 'package:adhan/adhan.dart';
import 'package:hijri/hijri_calendar.dart';

/// The usual calculation method for a country (ISO code). MWL when unknown.
int suggestedMethod(String? countryCode) =>
    switch (countryCode?.trim().toUpperCase()) {
      'US' || 'CA' => 2,
      'PK' || 'BD' || 'IN' => 1,
      'SA' => 4,
      'EG' => 5,
      'IR' => 7,
      'KW' => 9,
      'QA' => 10,
      'SG' => 11,
      'TR' => 13,
      'AE' => 16,
      _ => 3,
    };

/// Calculates UTC instants for the requested civil date at the given place.
/// Convert each instant separately when presenting it in a local time zone.
Map<String, DateTime> calculatePrayerTimes({
  required DateTime date,
  required double latitude,
  required double longitude,
  int? method,
  String? countryCode,
  bool hanafi = false,
}) {
  final coordinates = Coordinates(latitude, longitude, validate: true);
  final selectedMethod = method ?? suggestedMethod(countryCode);
  final parameters = switch (selectedMethod) {
    0 => CalculationParameters(fajrAngle: 16, maghribAngle: 4, ishaAngle: 14),
    1 => CalculationMethod.karachi.getParameters(),
    2 => CalculationMethod.north_america.getParameters(),
    3 => CalculationMethod.muslim_world_league.getParameters(),
    4 => CalculationMethod.umm_al_qura.getParameters(),
    5 => CalculationMethod.egyptian.getParameters(),
    7 => CalculationMethod.tehran.getParameters(),
    8 => CalculationParameters(fajrAngle: 19.5, ishaInterval: 90),
    9 => CalculationMethod.kuwait.getParameters(),
    10 => CalculationMethod.qatar.getParameters(),
    11 => CalculationMethod.singapore.getParameters(),
    12 => CalculationParameters(fajrAngle: 12, ishaAngle: 12),
    13 => CalculationMethod.turkey.getParameters(),
    14 => CalculationParameters(fajrAngle: 16, ishaAngle: 15),
    15 => CalculationMethod.moon_sighting_committee.getParameters(),
    16 => CalculationMethod.dubai.getParameters(),
    99 => CalculationParameters(fajrAngle: 14.7, ishaAngle: 13.7),
    _ => throw ArgumentError.value(method, 'method'),
  };
  if (selectedMethod == 4 && HijriCalendar.fromDate(date).hMonth == 9) {
    parameters.ishaInterval = 120;
  }
  parameters.madhab = hanafi ? Madhab.hanafi : Madhab.shafi;
  if (latitude.abs() >= 48) {
    parameters.highLatitudeRule = HighLatitudeRule.seventh_of_the_night;
  }
  final times = PrayerTimes.utc(
    coordinates,
    DateComponents.from(date),
    parameters,
  );
  return {
    'Imsak': times.fajr.subtract(const Duration(minutes: 10)),
    'Fajr': times.fajr,
    'Sunrise': times.sunrise,
    'Dhuhr': times.dhuhr,
    'Asr': times.asr,
    'Maghrib': times.maghrib,
    'Isha': times.isha,
  };
}
