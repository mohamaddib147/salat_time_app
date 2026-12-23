import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'prayer_calculator.dart';

const dailyPrayers = ['Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'];

class PrayerSchedule {
  final double latitude;
  final double longitude;
  final int method;
  final bool hanafi;
  final Map<String, int> offsets;

  PrayerSchedule(
    this.latitude,
    this.longitude,
    this.method,
    this.hanafi,
    this.offsets,
  );

  static PrayerSchedule? fromPreferences(SharedPreferences prefs) {
    final lat = prefs.getDouble('lastLatitude');
    final lon = prefs.getDouble('lastLongitude');
    if (lat == null || lon == null) return null;
    final offsets = <String, int>{};
    final stored = prefs.getString('perPrayerOffsets');
    if (stored != null) {
      try {
        final values = jsonDecode(stored);
        if (values is Map<String, dynamic>) {
          for (final entry in values.entries) {
            offsets[entry.key] =
                int.tryParse(entry.value.toString())?.clamp(-60, 60) ?? 0;
          }
        }
      } on FormatException {
        // Malformed legacy settings use unadjusted times.
      }
    } else {
      for (final name in ['Imsak', 'Sunrise', ...dailyPrayers]) {
        offsets[name] = prefs.getInt('timeOffsetMinutes') ?? 0;
      }
    }
    return PrayerSchedule(
      lat,
      lon,
      prefs.getInt('calculationMethod') ?? 2,
      prefs.getBool('hanafiAsr') ?? false,
      offsets,
    );
  }

  Map<String, DateTime> day(DateTime date) {
    final times = calculatePrayerTimes(
      date: date,
      latitude: latitude,
      longitude: longitude,
      method: method,
      hanafi: hanafi,
    );
    final adjusted = times.map(
      (name, time) =>
          MapEntry(name, time.add(Duration(minutes: offsets[name] ?? 0))),
    );
    // Follows the adjusted Fajr so a Fajr offset can never put Imsak after it.
    adjusted['Imsak'] = adjusted['Fajr']!.subtract(const Duration(minutes: 10));
    return adjusted;
  }

  // Include yesterday's after-midnight Isha and tomorrow's actual Fajr.
  // Return the first upcoming occurrence of each prayer for the stable Android alarm IDs.
  List<MapEntry<String, DateTime>> upcoming(DateTime now) {
    final earliest = <String, DateTime>{};
    for (final delta in [-1, 0, 1]) {
      final times = day(DateTime.utc(now.year, now.month, now.day + delta));
      for (final name in dailyPrayers) {
        final time = times[name]!;
        if (time.isAfter(now) && !earliest.containsKey(name)) {
          earliest[name] = time;
        }
      }
    }
    return earliest.entries.toList()
      ..sort((a, b) => a.value.compareTo(b.value));
  }
}
