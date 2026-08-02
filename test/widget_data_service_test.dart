import 'package:flutter_test/flutter_test.dart';
import 'package:salat_time/services/widget_data_service.dart';

void main() {
  group('WidgetDataService.computeNextFromTimingsForTest', () {
    // Common timings map similar to Aladhan (24h local strings)
    final baseTimings = <String, dynamic>{
      'Fajr': '05:00',
      'Sunrise': '06:15',
      'Dhuhr': '12:30',
      'Asr': '15:45',
      'Maghrib': '18:20',
      'Isha': '19:45',
    };
    final zeroOffsets = <String, int>{
      'Imsak': 0, 'Fajr': 0, 'Sunrise': 0, 'Dhuhr': 0, 'Asr': 0, 'Maghrib': 0, 'Isha': 0,
    };

    // Build a (nowLocal, nowUtc) pair that always represent the exact same instant,
    // regardless of the machine's timezone - mirrors how the real code derives them
    // from DateTime.now()/DateTime.now().toUtc(). Hardcoding independent local/UTC
    // wall-clock values (as earlier versions of this file did) only works when the
    // test runs on a UTC+0 machine and produces spurious failures/passes elsewhere.
    (DateTime, DateTime) instant(int y, int m, int d, int h, int min, int s) {
      final local = DateTime(y, m, d, h, min, s);
      return (local, local.toUtc());
    }

    test('mid-day: next is Dhuhr just before it', () {
      final (nowLocal, nowUtc) = instant(2025, 8, 21, 12, 29, 10);

      final (name, timeUtc) = WidgetDataService.computeNextFromTimingsForTest(
        baseTimings, zeroOffsets, nowUtc: nowUtc, nowLocal: nowLocal,
      );

      expect(name, 'Dhuhr');
      expect(timeUtc, isNotNull);
      // The computed time should be after now (by more than the 30s buffer)
      expect(timeUtc!.isAfter(nowUtc.add(const Duration(seconds: 30))), isTrue);
    });

    test('buffer window: prayer within 10s should skip to next', () {
      // Now at 12:29:50, Dhuhr at 12:30:00 (10s ahead) -> within 30s buffer => expect Asr
      final (nowLocal, nowUtc) = instant(2025, 8, 21, 12, 29, 50);

      final (name, _) = WidgetDataService.computeNextFromTimingsForTest(
        baseTimings, zeroOffsets, nowUtc: nowUtc, nowLocal: nowLocal,
      );

      expect(name, 'Asr');
    });

    test('after Isha: fallback to tomorrow Fajr', () {
      // After all prayers today -> expect tomorrow's Fajr
      final (nowLocal, nowUtc) = instant(2025, 8, 21, 22, 0, 0);

      final (name, timeUtc) = WidgetDataService.computeNextFromTimingsForTest(
        baseTimings, zeroOffsets, nowUtc: nowUtc, nowLocal: nowLocal,
      );

      expect(name, 'Fajr');
      expect(timeUtc, isNotNull);
      // Should be 2025-08-22T05:00 local, converted to UTC the same way the
      // production code would.
      expect(timeUtc, DateTime(2025, 8, 22, 5, 0).toUtc());
    });

    test('offsets applied: +10min to Asr shifts next selection', () {
      final offsets = Map<String, int>.from(zeroOffsets);
      offsets['Asr'] = 10; // delay Asr by 10 minutes

      // At 12:29:50 (Dhuhr at 12:30 within 10s buffer) -> skip Dhuhr, next is Asr 15:55 due to offset
      final (nowLocal, nowUtc) = instant(2025, 8, 21, 12, 29, 50);

      final (name, _) = WidgetDataService.computeNextFromTimingsForTest(
        baseTimings, offsets, nowUtc: nowUtc, nowLocal: nowLocal,
      );

      expect(name, 'Asr');
    });

    test('midnight rollover: fallback Fajr is dated the next calendar day', () {
      // Just before midnight, all of today's prayers have passed.
      final (nowLocal, nowUtc) = instant(2025, 8, 21, 23, 59, 50);

      final (name, timeUtc) = WidgetDataService.computeNextFromTimingsForTest(
        baseTimings, zeroOffsets, nowUtc: nowUtc, nowLocal: nowLocal,
      );

      expect(name, 'Fajr');
      expect(timeUtc, isNotNull);
      // The fallback Fajr must be on the next local calendar day (2025-08-22),
      // not today's date - and must be strictly after "now".
      expect(timeUtc, DateTime(2025, 8, 22, 5, 0).toUtc());
      expect(timeUtc!.isAfter(nowUtc), isTrue);
    });

    test('exact 30s buffer boundary: a prayer exactly at now+30s is skipped', () {
      // Dhuhr at 12:30:00, now is exactly 12:29:30 -> dtUtc == nowUtc + 30s exactly,
      // which is NOT strictly after, so Dhuhr should be skipped in favor of Asr.
      final (nowLocal, nowUtc) = instant(2025, 8, 21, 12, 29, 30);

      final (name, _) = WidgetDataService.computeNextFromTimingsForTest(
        baseTimings, zeroOffsets, nowUtc: nowUtc, nowLocal: nowLocal,
      );

      expect(name, 'Asr');
    });
  });
}
