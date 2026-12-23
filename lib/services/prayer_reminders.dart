import 'package:shared_preferences/shared_preferences.dart';

const reminderLeadKey = 'prayerReminderLeadMinutes';
const reminderLeadOptions = [0, 5, 10, 15, 20, 30];

int reminderLeadMinutes(SharedPreferences prefs) {
  final minutes = prefs.getInt(reminderLeadKey) ?? 0;
  return reminderLeadOptions.contains(minutes) ? minutes : 0;
}

String reminderEnabledKey(String prayer) => 'prayerReminderEnabled$prayer';

Map<String, DateTime> upcomingReminders(
  Iterable<MapEntry<String, DateTime>> prayers, {
  required int leadMinutes,
  required Set<String> disabled,
  required DateTime now,
}) {
  if (leadMinutes == 0) return {};
  final lead = Duration(minutes: leadMinutes);
  final reminders = <String, DateTime>{};
  for (final prayer in prayers) {
    final time = prayer.value.subtract(lead);
    if (!disabled.contains(prayer.key) && time.isAfter(now)) {
      reminders.putIfAbsent(prayer.key, () => time);
    }
  }
  return reminders;
}
