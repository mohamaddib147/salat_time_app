import 'package:android_alarm_manager_plus/android_alarm_manager_plus.dart';
import 'prayer_schedule.dart';
import 'prayer_reminders.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'notification_service.dart';
import 'permission_service.dart';
import 'dart:io';
import 'widget_data_service.dart';

// The callback MUST be a top-level or static function for background execution.
@pragma('vm:entry-point')
Future<void> adhanCallback(int id) async {
  final isTest =
      id >= _idFajr + _testAlarmBase && id <= _idIsha + _testAlarmBase;
  final prayerName = _prayerNameFromId(isTest ? id - _testAlarmBase : id);
  if (prayerName == null) return;
  final prefs = await SharedPreferences.getInstance();
  await prefs.reload();
  final label = isTest ? 'Test' : prayerName;
  try {
    final key = prayerName.toLowerCase();
    if (!prayerAlertEnabled(prefs, prayerName)) {
      await _recordAlarm('skipped', label, 'muted');
      return;
    }
    if (Platform.isAndroid && !await PermissionService.notificationsAllowed()) {
      await _recordAlarm('skipped', label, 'notifications');
      return;
    }
    final notifications = NotificationService();
    await notifications.init();
    if (!isTest && reminderLeadMinutes(prefs) > 0) {
      await notifications.cancelPrayerReminder(_reminderId(prayerName));
    }
    await notifications.showAdhanNotification(
      prayerName,
      recording:
          prefs.getString('adhan_file_$key') ??
          prefs.getString('adhan_variant_file'),
      isTest: isTest,
    );
    await _recordAlarm('fired', label);
  } catch (_) {
    await _recordAlarm('skipped', label, 'failed');
  } finally {
    if (!isTest) {
      await PrayerTimeScheduler.reschedule();
      await WidgetDataService.updateNextPrayerData();
    }
  }
}

bool prayerAlertEnabled(SharedPreferences prefs, String name) =>
    (prefs.getBool('notifications_enabled') ?? true) &&
    (prefs.getBool('adhan_enabled_${name.toLowerCase()}') ?? true);

int _reminderId(String name) => 2201 + dailyPrayers.indexOf(name);
bool _remindersEnabled(SharedPreferences prefs, String name) =>
    (prefs.getBool('notifications_enabled') ?? true) &&
    (prefs.getBool(reminderEnabledKey(name)) ?? true);

@pragma('vm:entry-point')
Future<void> prayerReminderCallback(int id, Map<String, dynamic> params) async {
  final index = id - _reminderId(dailyPrayers.first);
  if (index < 0 || index >= dailyPrayers.length) return;
  final name = dailyPrayers[index];
  final prefs = await SharedPreferences.getInstance();
  await prefs.reload();
  final lead = reminderLeadMinutes(prefs);
  if (lead == 0 || params['lead'] != lead || !_remindersEnabled(prefs, name)) {
    return;
  }
  final now = DateTime.now();
  final prayer =
      Map.fromEntries(
        PrayerSchedule.fromPreferences(prefs)?.upcoming(now) ??
            <MapEntry<String, DateTime>>[],
      )[name];
  if (prayer == null || prayer.millisecondsSinceEpoch != params['prayerTime']) {
    return;
  }
  if (prayer.difference(now) > Duration(minutes: lead)) return;
  if (Platform.isAndroid && !await PermissionService.notificationsAllowed()) {
    return;
  }
  final notifications = NotificationService();
  await notifications.init();
  await notifications.showPrayerReminder(id, name, prayer, now);
}

// A separate callback to refresh the home widget periodically
@pragma('vm:entry-point')
Future<void> widgetRefreshCallback() async {
  try {
    // Minimal init: compute using stored prefs if provider not available
    await WidgetDataService.updateNextPrayerData();
    // Schedule next refresh
    await PrayerTimeScheduler.scheduleWidgetRefresh();
    // Also ensure daily reschedule is set
    await PrayerTimeScheduler.scheduleDailyReschedule();
  } catch (_) {}
}

// Assign stable IDs per prayer so we can infer the name in the callback
const int _testAlarmBase = 100;
const int _idFajr = 2001;
const int _idDhuhr = 2002;
const int _idAsr = 2003;
const int _idMaghrib = 2004;
const int _idIsha = 2005;

String? _prayerNameFromId(int id) {
  switch (id) {
    case _idFajr:
      return 'Fajr';
    case _idDhuhr:
      return 'Dhuhr';
    case _idAsr:
      return 'Asr';
    case _idMaghrib:
      return 'Maghrib';
    case _idIsha:
      return 'Isha';
    default:
      return null;
  }
}

const alarmEventsKey = 'adhanAlarmEvents';
String scheduledPrayerKey(String name) => 'adhanScheduled$name';

Future<void> _recordAlarm(
  String event,
  String prayer, [
  String reason = '',
]) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.reload();
  final history = prefs.getStringList(alarmEventsKey) ?? [];
  await prefs.setStringList(alarmEventsKey, [
    '${DateTime.now().millisecondsSinceEpoch}|$event|$prayer|$reason',
    ...history.take(19),
  ]);
}

class PrayerTimeScheduler {
  static Future<void> initialize() async {
    await AndroidAlarmManager.initialize();
    // Ensure we have a daily rescheduler in place
    await scheduleDailyReschedule();
  }

  static Future<void> reschedule() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      final schedule = PrayerSchedule.fromPreferences(prefs);
      final upcoming = Map<String, DateTime>.fromEntries(
        schedule?.upcoming(DateTime.now()) ?? [],
      );
      final exact = await PermissionService.exactAlarmsAllowed();
      for (final name in dailyPrayers) {
        final alarmId = _idFajr + dailyPrayers.indexOf(name);
        final dt = upcoming[name];
        final key = scheduledPrayerKey(name);
        final previous = prefs.getInt(key);
        if (dt == null || !prayerAlertEnabled(prefs, name)) {
          await AndroidAlarmManager.cancel(alarmId);
          if (previous != null) {
            await prefs.remove(key);
            await _recordAlarm(
              'skipped',
              name,
              dt == null ? 'location' : 'muted',
            );
          }
          continue;
        }
        final registered = await AndroidAlarmManager.oneShotAt(
          dt,
          alarmId,
          adhanCallback,
          exact: exact,
          wakeup: true,
          alarmClock: exact,
          rescheduleOnReboot: true,
          allowWhileIdle: true,
        );
        if (registered) {
          final timestamp = dt.millisecondsSinceEpoch;
          await prefs.setInt(key, timestamp);
          if (previous != timestamp) await _recordAlarm('scheduled', name);
        } else {
          await prefs.remove(key);
          await _recordAlarm('skipped', name, 'failed');
        }
      }
      if (prefs.containsKey(reminderLeadKey)) {
        await _rescheduleReminders(prefs, schedule, exact);
      }
    } catch (_) {}
  }

  static Future<void> _rescheduleReminders(
    SharedPreferences prefs,
    PrayerSchedule? schedule,
    bool exact,
  ) async {
    final now = DateTime.now();
    final lead = reminderLeadMinutes(prefs);
    final duration = Duration(minutes: lead);
    final disabled =
        dailyPrayers.where((name) => !_remindersEnabled(prefs, name)).toSet();
    final reminders = upcomingReminders(
      schedule?.upcoming(now.add(duration)) ?? [],
      leadMinutes: lead,
      disabled: disabled,
      now: now,
    );
    for (final name in dailyPrayers) {
      final id = _reminderId(name);
      final time = reminders[name];
      if (time == null) {
        await AndroidAlarmManager.cancel(id);
        if (lead == 0 || disabled.contains(name) || schedule == null) {
          await NotificationService().cancelPrayerReminder(id);
        }
        continue;
      }
      await AndroidAlarmManager.oneShotAt(
        time,
        id,
        prayerReminderCallback,
        exact: exact,
        wakeup: true,
        rescheduleOnReboot: true,
        allowWhileIdle: true,
        params: {
          'lead': lead,
          'prayerTime': time.add(duration).millisecondsSinceEpoch,
        },
      );
    }
  }

  // Schedule a repeating-like refresh by scheduling the next one each run
  static Future<void> scheduleWidgetRefresh({
    Duration interval = const Duration(minutes: 5),
  }) async {
    try {
      final when = DateTime.now().add(interval);
      await AndroidAlarmManager.oneShotAt(
        when,
        2999, // unique ID for widget refresh
        widgetRefreshCallback,
        exact: false,
        wakeup: true,
        rescheduleOnReboot: true,
        allowWhileIdle: true,
      );
    } catch (_) {}
  }

  // Schedules a test Adhan alarm in [delay] for the given [prayerName]
  static Future<bool> scheduleTestAlarm({
    Duration delay = const Duration(minutes: 1),
    String prayerName = 'Asr',
  }) async {
    final index = dailyPrayers.indexOf(prayerName);
    if (index < 0 || !await PermissionService.exactAlarmsAllowed()) {
      return false;
    }
    try {
      final registered = await AndroidAlarmManager.oneShotAt(
        DateTime.now().add(delay),
        _idFajr + index + _testAlarmBase,
        adhanCallback,
        exact: true,
        wakeup: true,
        allowWhileIdle: true,
      );
      await _recordAlarm(
        registered ? 'scheduled' : 'skipped',
        'Test',
        registered ? '' : 'failed',
      );
      return registered;
    } catch (_) {
      return false;
    }
  }

  // Schedules a daily callback slightly after midnight to (re-)schedule the new day's alarms
  static Future<void> scheduleDailyReschedule() async {
    try {
      final now = DateTime.now();
      final tomorrow = DateTime(now.year, now.month, now.day + 1);
      // Schedule at 00:05 local time to avoid day boundary race
      final at = DateTime(tomorrow.year, tomorrow.month, tomorrow.day, 0, 5);
      await AndroidAlarmManager.oneShotAt(
        at,
        2997,
        _dailyRescheduleCallback,
        exact: await PermissionService.exactAlarmsAllowed(),
        wakeup: true,
        rescheduleOnReboot: true,
        allowWhileIdle: true,
      );
    } catch (_) {}
  }
}

// Background entry point to reschedule today's alarms using stored prefs
@pragma('vm:entry-point')
Future<void> _dailyRescheduleCallback() async {
  try {
    await PrayerTimeScheduler.reschedule();
    // Push the new day's next-prayer data to the widget immediately rather than
    // waiting for the next periodic widgetRefreshCallback tick (up to 5 minutes).
    await WidgetDataService.updateNextPrayerData();
    // Reschedule again for the next day
    await PrayerTimeScheduler.scheduleDailyReschedule();
  } catch (_) {}
}
