import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';

class PermissionService {
  static const _settings = MethodChannel('salat_time/adhan_settings');

  static bool get isAndroid => defaultTargetPlatform == TargetPlatform.android;
  static AndroidFlutterLocalNotificationsPlugin? get _notifications =>
      FlutterLocalNotificationsPlugin()
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();

  static Future<bool> notificationsAllowed() async =>
      await _notifications?.areNotificationsEnabled() ?? false;

  static Future<bool> exactAlarmsAllowed() async =>
      !Platform.isAndroid || await Permission.scheduleExactAlarm.isGranted;

  static Future<bool> batteryExempt() async =>
      await _settings.invokeMethod<bool>('batteryExempt') ?? false;

  static Future<void> enableNotifications() async {
    if (await _notifications?.requestNotificationsPermission() != true) {
      await _settings.invokeMethod<void>('notifications');
    }
  }

  /// ISO country code for suggesting a calculation method. Needs no permission.
  static Future<String?> country() async {
    try {
      final code = await _settings.invokeMethod<Object?>('country');
      if (code is String && code.isNotEmpty) return code;
    } on PlatformException {
      // Fall back to the device locale.
    } on MissingPluginException {
      // Not Android.
    }
    return PlatformDispatcher.instance.locale.countryCode;
  }

  static Future<void> openExactAlarms() =>
      _settings.invokeMethod<void>('exactAlarms');
  static Future<void> openBatterySettings() =>
      _settings.invokeMethod<void>('battery');
}
