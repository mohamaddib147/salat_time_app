import 'package:android_alarm_manager_plus/android_alarm_manager_plus.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salat_time/services/prayer_reminders.dart';
import 'package:salat_time/services/prayer_schedule.dart';
import 'package:salat_time/services/prayer_time_scheduler.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'after Isha, tomorrow’s Fajr uses tomorrow’s calculated prayer time',
    () {
      final schedule = PrayerSchedule(33.89, 35.50, 3, false, {});
      final today = DateTime.utc(2026, 11, 21);
      final tomorrow = DateTime.utc(2026, 11, 22);
      final now = schedule.day(today)['Isha']!.add(const Duration(minutes: 1));
      final reminders = upcomingReminders(
        schedule.upcoming(now),
        leadMinutes: 20,
        disabled: {},
        now: now,
      );
      expect(
        reminders['Fajr'],
        schedule.day(tomorrow)['Fajr']!.subtract(const Duration(minutes: 20)),
      );
    },
  );

  test(
    'skips elapsed and disabled reminders and includes tomorrow after Isha',
    () {
      final now = DateTime.utc(2026, 11, 21, 22);
      final prayers = {
        'Isha': now.add(const Duration(minutes: 5)),
        'Fajr': DateTime.utc(2026, 11, 22, 5),
        'Dhuhr': DateTime.utc(2026, 11, 22, 12),
      };
      expect(
        upcomingReminders(
          prayers.entries,
          leadMinutes: 10,
          disabled: {'Dhuhr'},
          now: now,
        ),
        {'Fajr': DateTime.utc(2026, 11, 22, 4, 50)},
      );
      expect(
        upcomingReminders(
          prayers.entries,
          leadMinutes: 0,
          disabled: {},
          now: now,
        ),
        isEmpty,
      );
    },
  );

  test(
    'Android reminder IDs are separate and follow lead, offsets and mute',
    () async {
      SharedPreferences.setMockInitialValues({
        'lastLatitude': 33.89,
        'lastLongitude': 35.50,
        reminderLeadKey: 10,
        reminderEnabledKey('Asr'): false,
      });
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      const alarms = AndroidAlarmManager.channel;
      const notifications = MethodChannel(
        'dexterous.com/flutter/local_notifications',
      );
      final scheduled = <int, List<dynamic>>{};
      final cancelled = <int>[];
      messenger.setMockMethodCallHandler(alarms, (call) async {
        final args = call.arguments as List<dynamic>;
        if (call.method == 'Alarm.oneShotAt') scheduled[args.first] = args;
        if (call.method == 'Alarm.cancel') cancelled.add(args.first);
        return true;
      });
      messenger.setMockMethodCallHandler(notifications, (_) async => null);
      addTearDown(() {
        messenger.setMockMethodCallHandler(alarms, null);
        messenger.setMockMethodCallHandler(notifications, null);
      });
      await PrayerTimeScheduler.reschedule();
      expect(scheduled.keys, containsAll([2001, 2003, 2201]));
      expect(scheduled.containsKey(2203), isFalse);
      expect(cancelled, contains(2203));
      final first = scheduled[2201]!;
      expect(first[6], isTrue, reason: 'reschedule on reboot');
      final params = first.last as Map;
      expect(
        first[5],
        params['prayerTime'] - const Duration(minutes: 10).inMilliseconds,
      );
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('perPrayerOffsets', '{"Fajr":7}');
      await prefs.setInt(reminderLeadKey, 15);
      await PrayerTimeScheduler.reschedule();
      final rescheduled = scheduled[2201]!;
      expect(
        rescheduled[5],
        first[5] + const Duration(minutes: 2).inMilliseconds,
      );
      expect(rescheduled.last['lead'], 15);

      for (final disable in [
        () => prefs.setInt(reminderLeadKey, 0),
        () async {
          await prefs.setInt(reminderLeadKey, 15);
          await prefs.setBool('notifications_enabled', false);
        },
      ]) {
        await disable();
        scheduled.clear();
        cancelled.clear();
        await PrayerTimeScheduler.reschedule();
        expect(scheduled.keys.where((id) => id >= 2201 && id <= 2205), isEmpty);
        expect(cancelled, containsAll([2201, 2202, 2203, 2204, 2205]));
      }
    },
  );

  test('invalidated reminder callbacks stay silent', () async {
    SharedPreferences.setMockInitialValues({
      'lastLatitude': 33.89,
      'lastLongitude': 35.50,
      reminderLeadKey: 10,
    });
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now();
    final schedule = PrayerSchedule.fromPreferences(prefs)!;
    final at =
        schedule.upcoming(now).firstWhere((entry) => entry.key == 'Fajr').value;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const notifications = MethodChannel(
      'dexterous.com/flutter/local_notifications',
    );
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(notifications, (call) async {
      calls.add(call);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(notifications, null));
    await prayerReminderCallback(2201, {
      'lead': 5,
      'prayerTime': at.millisecondsSinceEpoch,
    });
    await prayerReminderCallback(2201, {
      'lead': 10,
      'prayerTime': at.millisecondsSinceEpoch - 1000,
    });
    await prefs.setBool(reminderEnabledKey('Fajr'), false);
    await prayerReminderCallback(2201, {
      'lead': 10,
      'prayerTime': at.millisecondsSinceEpoch,
    });
    expect(calls, isEmpty);
  });
}
