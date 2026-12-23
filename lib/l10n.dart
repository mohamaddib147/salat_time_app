// The app's two languages, English and Arabic, from one saved choice.
import 'package:flutter/material.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

const languageKey = 'adhanSetupLanguage';
final appLocale = ValueNotifier(const Locale('en'));

/// The saved language, else the device language. Also works in background isolates.
String savedLanguage(SharedPreferences prefs) =>
    (prefs.getString(languageKey) ??
                WidgetsBinding.instance.platformDispatcher.locale.languageCode) ==
            'ar'
        ? 'ar'
        : 'en';

Future<void> loadLanguage() async {
  await initializeDateFormatting();
  _apply(savedLanguage(await SharedPreferences.getInstance()));
}

Future<void> setAppLanguage(String code) async {
  await initializeDateFormatting();
  _apply(code);
  await (await SharedPreferences.getInstance()).setString(languageKey, code);
}

void _apply(String code) {
  Intl.defaultLocale = code;
  HijriCalendar.language = code;
  appLocale.value = Locale(code);
}

/// For code without a BuildContext, such as error messages.
String trGlobal(String english, String arabic) =>
    appLocale.value.languageCode == 'ar' ? arabic : english;

extension Translate on BuildContext {
  bool get isArabic => Localizations.localeOf(this).languageCode == 'ar';
  String tr(String english, String arabic) => isArabic ? arabic : english;
}

const _prayerNamesArabic = {
  'Imsak': 'الإمساك',
  'Fajr': 'الفجر',
  'Sunrise': 'الشروق',
  'Dhuhr': 'الظهر',
  'Asr': 'العصر',
  'Maghrib': 'المغرب',
  'Isha': 'العشاء',
};

/// Prayer keys stay English in storage and alarms; translate only for display.
String prayerLabel(String key, {required bool arabic}) =>
    arabic ? _prayerNamesArabic[key] ?? key : key;
