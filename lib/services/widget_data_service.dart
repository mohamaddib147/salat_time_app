import 'dart:async';
import 'dart:convert';
import 'package:home_widget/home_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'prayer_schedule.dart';

// Single source of truth for the home-screen widget's "next prayer" data.
// The native widget provider (NextPrayerWidgetProvider.java) only displays
// whatever is written here - it does not recompute or fetch independently.
class WidgetDataService {
  static const String appGroupId =
      'group.com.example.salat_time'; // iOS App Group (update in iOS setup)
  static const String androidWidgetProvider =
      'io.github.mohamaddib147.salattime.NextPrayerWidgetProvider';

  static const String keyNextPrayerName = 'widget_next_prayer_name';
  static const String keyNextPrayerCountdown = 'widget_next_prayer_countdown';
  static const String keyNextPrayerEpoch =
      'widget_next_prayer_epoch'; // milliseconds since epoch as String

  // Compute next prayer using PrayerTimesProvider logic and persist for widgets
  static Future<void> updateNextPrayerData() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      await prefs.reload();
      final schedule = PrayerSchedule.fromPreferences(prefs);
      final now = DateTime.now();
      final upcoming = schedule?.upcoming(now) ?? [];
      final next = upcoming.firstOrNull;
      if (schedule == null || next == null) {
        await _saveForWidget('-', '--:--:--');
        return;
      }
      final nextName = next.key;
      final nextTime = next.value;
      final times = schedule.day(now);
      // Normalize to UTC for consistent math across app/widget
      final nextUtc = nextTime.toUtc();
      final nowUtc = DateTime.now().toUtc();
      Duration diff = nextUtc.difference(nowUtc);
      if (diff.isNegative) diff = Duration.zero;
      final countdown = _formatDuration(diff);

      await prefs.setString(keyNextPrayerName, nextName);
      await prefs.setString(keyNextPrayerCountdown, countdown);
      // Store epoch as string to avoid platform int size limits; use UTC epoch
      await prefs.setString(
        keyNextPrayerEpoch,
        nextUtc.millisecondsSinceEpoch.toString(),
      );

      await _saveForWidget(
        nextName,
        countdown,
        epochMillis: nextUtc.millisecondsSinceEpoch,
        schedule: {
          'next': nextName,
          'epoch': nextUtc.millisecondsSinceEpoch,
          'clock24': prefs.getBool('is24HourFormat') ?? false,
          'upcoming': {
            for (final entry in upcoming)
              entry.key: entry.value.millisecondsSinceEpoch,
          },
          'times': {
            for (final name in dailyPrayers)
              name: times[name]!.millisecondsSinceEpoch,
          },
        },
      );
    } catch (_) {
      // Silent fail; widgets will show dashes
      await _saveForWidget('-', '--:--:--');
    }
  }

  static String _formatDuration(Duration d) {
    final hours = d.inHours;
    final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '${hours.toString().padLeft(2, '0')}:$minutes:$seconds';
  }

  static Future<void> _saveForWidget(
    String name,
    String countdown, {
    int? epochMillis,
    Map<String, dynamic>? schedule,
  }) async {
    await HomeWidget.saveWidgetData<String>(
      'widget_schedule',
      jsonEncode(schedule ?? {}),
    );
    await HomeWidget.saveWidgetData<String>(keyNextPrayerName, name);
    await HomeWidget.saveWidgetData<String>(keyNextPrayerCountdown, countdown);
    await HomeWidget.saveWidgetData<String>(
      keyNextPrayerEpoch,
      (epochMillis ?? 0).toString(),
    );
    await refreshWidgets();
  }

  static Future<void> refreshWidgets() async {
    // qualifiedAndroidName (not name/androidName) tells the native side to use
    // androidWidgetProvider as-is; the other two params get prefixed with the
    // app's package name, which would double it since it's already qualified.
    await HomeWidget.updateWidget(
      qualifiedAndroidName: androidWidgetProvider,
      iOSName: 'NextPrayerWidget',
    );
    for (final style in [
      'SplitHorizonWidgetProvider',
      'ArchPillWidgetProvider',
    ]) {
      await HomeWidget.updateWidget(
        qualifiedAndroidName: 'io.github.mohamaddib147.salattime.$style',
      );
    }
  }
}
