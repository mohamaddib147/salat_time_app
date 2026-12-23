import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../l10n.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  static const _adhanId = 1001;
  static const _defaultRecording = 'adhan_default.mp3';
  static const _recordings = {
    _defaultRecording,
    'adhan_fajr_zahrani.mp3',
    'adhan_madinah_archive.mp3',
    'adhan_makkah.mp3',
    'adhan_turkey.mp3',
  };

  final _plugin = FlutterLocalNotificationsPlugin();

  // Alarm callbacks run without the app, so read the language each time.
  Future<bool> _arabic() async {
    final prefs = await SharedPreferences.getInstance();
    return savedLanguage(prefs) == 'ar';
  }

  Future<void> init() async {
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    await _plugin.initialize(const InitializationSettings(android: android));
  }

  Future<void> showAdhanNotification(
    String prayerName, {
    required String? recording,
    bool isTest = false,
  }) async {
    final file =
        _recordings.contains(recording) ? recording! : _defaultRecording;
    final resource = file.split('.').first;
    final arabic = await _arabic();
    String t(String en, String ar) => arabic ? ar : en;
    final android = AndroidNotificationDetails(
      'adhan_sound_v1_$resource',
      '${t('Adhan', 'الأذان')} · ${resource.substring(6).replaceAll('_', ' ')}',
      channelDescription: t(
        'Scheduled Adhan using this recording',
        'الأذان المجدول بهذا التسجيل',
      ),
      importance: Importance.high,
      priority: Priority.high,
      sound: RawResourceAndroidNotificationSound(resource),
      audioAttributesUsage: AudioAttributesUsage.alarm,
      category: AndroidNotificationCategory.alarm,
      visibility: NotificationVisibility.public,
      timeoutAfter: const Duration(minutes: 6).inMilliseconds,
      actions: [
        AndroidNotificationAction(
          'STOP_ADHAN',
          t('Stop Adhan', 'إيقاف الأذان'),
          cancelNotification: true,
        ),
      ],
    );
    await _plugin.show(
      _adhanId,
      isTest
          ? t('Test Adhan', 'اختبار الأذان')
          : t('Time for Prayer', 'حان وقت الصلاة'),
      t(
        "It's time for $prayerName prayer",
        'حان الآن وقت صلاة ${prayerLabel(prayerName, arabic: true)}',
      ),
      NotificationDetails(android: android),
    );
  }

  Future<void> cancelAdhanNotification() => _plugin.cancel(_adhanId);

  Future<void> showPrayerReminder(
    int id,
    String prayer,
    DateTime prayerTime,
    DateTime now,
  ) async {
    final remaining = prayerTime.difference(now);
    if (remaining <= Duration.zero) return;
    final minutes =
        (remaining.inMilliseconds / Duration.millisecondsPerMinute).ceil();
    final arabic = await _arabic();
    String t(String en, String ar) => arabic ? ar : en;
    final name = prayerLabel(prayer, arabic: arabic);
    await _plugin.show(
      id,
      t('Prayer reminder', 'تذكير الصلاة'),
      minutes == 1
          ? t('$prayer is in 1 minute.', '$name بعد دقيقة واحدة.')
          : t(
            '$prayer is in $minutes minutes.',
            minutes == 2
                ? 'بقي دقيقتان على $name.'
                : 'بقي $minutes ${minutes <= 10 ? 'دقائق' : 'دقيقة'} على $name.',
          ),
      NotificationDetails(
        android: AndroidNotificationDetails(
          'prayer_reminders',
          t('Prayer reminders', 'تذكيرات الصلاة'),
          channelDescription: t(
            'Advance reminders before prayer times',
            'تنبيهات قبل أوقات الصلاة',
          ),
          importance: Importance.defaultImportance,
          enableVibration: false,
          category: AndroidNotificationCategory.reminder,
          timeoutAfter: remaining.inMilliseconds,
        ),
      ),
    );
  }

  Future<void> cancelPrayerReminder(int id) async {
    try {
      await _plugin.cancel(id);
    } on PlatformException {
      // A notification cancellation failure must not interrupt alarm scheduling.
    }
  }
}
