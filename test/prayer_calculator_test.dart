import 'package:flutter_test/flutter_test.dart';
import 'package:salat_time/services/prayer_calculator.dart';

void main() {
  // Independent AlAdhan /v1/timings/DD-MM-YYYY snapshots, ISO 8601.
  // Method 3 for Beirut/London, method 1 and school 1 for Karachi.
  // London uses latitudeAdjustmentMethod=2 (one seventh of the night).
  final cities = [
    (
      'Beirut',
      33.8938,
      35.5018,
      3,
      false,
      [2, 3, 2],
      [
        '05:15 06:43 11:47 14:32 16:52 18:15',
        '05:06 06:30 12:43 16:14 18:56 20:16',
        '04:27 05:51 11:22 14:29 16:53 18:12',
      ],
    ),
    (
      'London',
      51.5072,
      -0.1276,
      3,
      false,
      [0, 1, 0],
      [
        '05:59 08:00 12:10 14:00 16:21 18:15',
        '05:07 06:43 13:05 16:33 19:29 21:05',
        '04:49 06:42 11:45 14:18 16:47 18:32',
      ],
    ),
    (
      'Karachi',
      24.8607,
      67.0011,
      1,
      true,
      [5, 5, 5],
      [
        '05:58 07:19 12:41 16:28 18:04 19:24',
        '05:11 06:27 12:37 17:03 18:47 20:04',
        '05:18 06:35 12:16 16:20 17:57 19:14',
      ],
    ),
  ];
  final dates = ['2026-01-15', '2026-03-29', '2026-10-25'];
  const names = ['Fajr', 'Sunrise', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'];
  for (final (city, lat, lon, method, hanafi, offsets, rows) in cities) {
    for (final (i, day) in dates.indexed) {
      test('$city $day compared with AlAdhan', () {
        final times = calculatePrayerTimes(
          date: DateTime.parse(day),
          latitude: lat,
          longitude: lon,
          method: method,
          hanafi: hanafi,
        );
        final clocks = rows[i].split(' ');
        for (final (j, name) in names.indexed) {
          final expected = DateTime.parse(
            '${day}T${clocks[j]}Z',
          ).subtract(Duration(hours: offsets[i]));
          expect(times[name]!.isUtc, isTrue);
          expect(
            times[name]!.difference(expected).abs(),
            lessThanOrEqualTo(
              Duration(
                minutes:
                    city == 'London' && day == '2026-10-25' && name == 'Asr'
                        ? 3
                        : 2,
              ),
            ),
            reason: name,
          );
        }
      });
    }
  }

  test('summer Isha in Helsinki belongs to the following civil day', () {
    final times = calculatePrayerTimes(
      date: DateTime.utc(2026, 6, 21),
      latitude: 60.1699,
      longitude: 24.9384,
      method: 10,
    );
    final expected = DateTime.parse('2026-06-22T00:20:00+03:00');
    expect(
      times['Isha']!.difference(expected).abs(),
      lessThanOrEqualTo(const Duration(minutes: 2)),
    );
    expect(times['Isha']!.isAfter(times['Maghrib']!), isTrue);
  });

  test('country default, explicit method override and Ramadan Isha', () {
    Map<String, DateTime> makkah(int? method) => calculatePrayerTimes(
      date: DateTime.utc(2026, 3, 1),
      latitude: 21.42,
      longitude: 39.82,
      countryCode: 'sa',
      method: method,
    );
    expect(makkah(null), makkah(4));
    expect(makkah(3)['Isha'], isNot(makkah(null)['Isha']));
    expect(
      makkah(null)['Isha']!.difference(makkah(null)['Maghrib']!),
      const Duration(hours: 2),
    );
  });
}
