import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:android_alarm_manager_plus/android_alarm_manager_plus.dart';
import 'package:salat_time/services/prayer_time_scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salat_time/prayer_times_provider.dart';
import 'package:salat_time/services/prayer_calculator.dart';
import 'package:salat_time/services/prayer_schedule.dart';
import 'package:salat_time/services/widget_data_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('home_widget');
  late Map<String, dynamic> saved;
  setUp(() {
    saved = {};
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'saveWidgetData') {
            saved[call.arguments['id']] = call.arguments['data'];
          }
          return true;
        });
    SharedPreferences.setMockInitialValues({
      'lastLatitude': 33.89,
      'lastLongitude': 35.50,
      'lastLocationSource': 'address',
      'lastAddress': 'Beirut',
      'calculationMethod': 3,
      'is24HourFormat': true,
      'perPrayerOffsets': '{"Fajr":"7"}',
    });
  });
  tearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null),
  );

  test(
    'offline startup restores the manual city, clock and adjusted widget timetable',
    () async {
      final provider = PrayerTimesProvider();
      addTearDown(provider.dispose);
      await provider.initializeLocation();
      expect(provider.locationLabel, 'Beirut');
      expect(provider.is24HourFormat, true);
      final day = DateTime.now();
      final times = provider.getPrayerTimesForDate(day)!;
      final raw = calculatePrayerTimes(
        date: day,
        latitude: 33.89,
        longitude: 35.50,
        method: 3,
      );
      expect(times['Fajr'], raw['Fajr']!.add(const Duration(minutes: 7)));
      await WidgetDataService.updateNextPrayerData();
      final data = jsonDecode(saved['widget_schedule']);
      expect(data['times'], {
        for (final p in dailyPrayers) p: times[p]!.millisecondsSinceEpoch,
      });
      expect(
        data['epoch'],
        provider.nextPrayerDateTime!.millisecondsSinceEpoch,
      );
      expect(data['clock24'], true);
      final before = times['Asr']!;
      await provider.setHanafi(true);
      expect(
        provider.getPrayerTimesForDate(day)!['Asr']!.isAfter(before),
        true,
      );
      await provider.setPrayerOffset('Fajr', -3);
      expect(
        provider.getPrayerTimesForDate(day)!['Fajr'],
        raw['Fajr']!.subtract(const Duration(minutes: 3)),
      );
    },
  );

  test('no saved coordinates produces the empty widget state', () async {
    SharedPreferences.setMockInitialValues({});
    await WidgetDataService.updateNextPrayerData();
    expect(jsonDecode(saved['widget_schedule']), isEmpty);
    expect(saved[WidgetDataService.keyNextPrayerEpoch], '0');
  });

  test(
    'after Isha both next prayer and next Fajr alarm use the following day',
    () {
      final schedule = PrayerSchedule(51.5072, -0.1276, 3, false, {'Fajr': 5});
      final day = DateTime.utc(2026, 3, 28);
      final today = schedule.day(day);
      final tomorrow = schedule.day(DateTime.utc(2026, 3, 29));
      final upcoming = schedule.upcoming(today['Isha']!);
      expect(upcoming.first.key, 'Fajr');
      expect(upcoming.first.value, tomorrow['Fajr']);
      expect(
        upcoming.first.value,
        isNot(today['Fajr']!.add(const Duration(days: 1))),
      );
      expect(upcoming.map((e) => e.key).toSet(), dailyPrayers.toSet());
    },
  );

  test(
    'Android receives the same epochs as the widget and cancels muted alarms',
    () async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      const alarms = AndroidAlarmManager.channel;
      final scheduled = <int, int>{};
      final cancelled = <int>[];
      messenger.setMockMethodCallHandler(alarms, (call) async {
        final args = call.arguments as List;
        if (call.method == 'Alarm.oneShotAt') scheduled[args[0]] = args[5];
        if (call.method == 'Alarm.cancel') cancelled.add(args[0]);
        return true;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(alarms, null));
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('adhan_enabled_asr', false);
      await PrayerTimeScheduler.reschedule();
      await WidgetDataService.updateNextPrayerData();
      final upcoming = jsonDecode(saved['widget_schedule'])['upcoming'];
      expect(scheduled, {
        2001: upcoming['Fajr'],
        2002: upcoming['Dhuhr'],
        2004: upcoming['Maghrib'],
        2005: upcoming['Isha'],
      });
      expect(cancelled, [2003]);
      await prefs.setBool('notifications_enabled', false);
      scheduled.clear();
      cancelled.clear();
      await PrayerTimeScheduler.reschedule();
      expect(scheduled, isEmpty);
      expect(cancelled, [2001, 2002, 2003, 2004, 2005]);
    },
  );

  test(
    'test alarm uses a separate ID and honours current mute settings',
    () async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      const alarms = AndroidAlarmManager.channel;
      const notifications = MethodChannel(
        'dexterous.com/flutter/local_notifications',
      );
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(alarms, (call) async {
        calls.add(call);
        return true;
      });
      messenger.setMockMethodCallHandler(notifications, (call) async {
        calls.add(call);
        return true;
      });
      addTearDown(() {
        messenger.setMockMethodCallHandler(alarms, null);
        messenger.setMockMethodCallHandler(notifications, null);
      });
      expect(
        await PrayerTimeScheduler.scheduleTestAlarm(prayerName: 'Asr'),
        isTrue,
      );
      expect((calls.single.arguments as List).first, 2103);
      calls.clear();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('adhan_enabled_asr', false);
      await adhanCallback(2103);
      expect(calls, isEmpty);
      await prefs.setBool('adhan_enabled_asr', true);
      await prefs.setBool('notifications_enabled', false);
      await adhanCallback(2103);
      expect(calls, isEmpty);
      await prefs.setBool('notifications_enabled', true);
      await prefs.setString('adhan_file_asr', 'adhan_turkey.mp3');
      await adhanCallback(2103);
      final posted = calls.where((call) => call.method == 'show').single;
      expect(posted.arguments.toString(), contains('adhan_turkey'));
      expect(posted.arguments.toString(), contains('STOP_ADHAN'));
    },
  );

  test('previous civil day contributes its after-midnight Isha', () {
    // Reykjavik uses UTC year-round, with sunset near midnight in June.
    final schedule = PrayerSchedule(64.1466, -21.9426, 10, false, {});
    final midnight = DateTime.utc(2026, 6, 22);
    final isha = schedule.day(DateTime.utc(2026, 6, 21))['Isha']!;
    expect(isha.isAfter(midnight), true);
    expect(Map.fromEntries(schedule.upcoming(midnight))['Isha'], isha);
    expect(
      schedule.upcoming(isha.subtract(const Duration(seconds: 1))).first.value,
      isha,
    );
  });
}
