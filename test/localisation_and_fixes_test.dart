import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:salat_time/adhan_reliability_screen.dart';
import 'package:salat_time/calendar_page.dart';
import 'package:salat_time/home_screen_new.dart';
import 'package:salat_time/l10n.dart';
import 'package:salat_time/prayer_times_provider.dart';
import 'package:salat_time/quran/quran_provider.dart';
import 'package:salat_time/services/notification_service.dart';
import 'package:salat_time/settings_screen.dart';
import 'package:salat_time/theme_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _location = {'lastLatitude': 33.89, 'lastLongitude': 35.50};

Widget _app(Widget home) => MultiProvider(
  providers: [
    ChangeNotifierProvider(create: (_) => PrayerTimesProvider()),
    ChangeNotifierProvider(create: (_) => QuranProvider()),
    ChangeNotifierProvider(create: (_) => AppThemeProvider()),
  ],
  child: ValueListenableBuilder<Locale>(
    valueListenable: appLocale,
    builder:
        (_, locale, _) => MaterialApp(
          locale: locale,
          supportedLocales: const [Locale('en'), Locale('ar')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: home,
        ),
  ),
);

void main() {
  tearDown(() => appLocale.value = const Locale('en'));

  Future<void> show(
    WidgetTester tester,
    Widget screen,
    Map<String, Object> saved, {
    String language = 'en',
  }) async {
    SharedPreferences.setMockInitialValues({
      languageKey: language,
      ...saved,
    });
    await loadLanguage();
    await tester.binding.setSurfaceSize(const Size(600, 1800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_app(screen));
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 2));
  }

  testWidgets('setup suggests the country method and saves it', (tester) async {
    const channel = MethodChannel('salat_time/adhan_settings');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      channel,
      (call) async => call.method == 'country' ? 'eg' : false,
    );
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await show(tester, const AdhanReliabilityScreen(onboarding: true), {});
    expect(
      find.text('Egyptian General Authority of Survey'),
      findsOneWidget,
    );
    await tester.tap(find.text('Continue to Home'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('calculationMethod'), 5);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a saved location is offered the country method', (tester) async {
    const channel = MethodChannel('salat_time/adhan_settings');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (_) async => 'eg');
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await show(tester, const HomeScreen(), _location);
    await tester.tap(find.text('Use suggested'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Keep it'), findsNothing);
    expect(
      (await SharedPreferences.getInstance()).getInt('calculationMethod'),
      5,
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a saved location without a method asks once', (tester) async {
    await show(tester, const HomeScreen(), _location);
    expect(find.text('Keep it'), findsOneWidget);
    await tester.tap(find.text('Keep it'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Keep it'), findsNothing);
    expect(
      (await SharedPreferences.getInstance()).getInt('calculationMethod'),
      2,
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Imsak shows on Home only when switched on', (tester) async {
    await show(tester, const HomeScreen(), {
      ..._location,
      'calculationMethod': 3,
      'show_imsak': true,
    });
    expect(find.text('Imsak'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await show(tester, const HomeScreen(), {
      ..._location,
      'calculationMethod': 3,
    });
    expect(find.text('Imsak'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Home reads right to left in Arabic', (tester) async {
    await show(tester, const HomeScreen(), {
      ..._location,
      'calculationMethod': 3,
    }, language: 'ar');
    expect(find.text('الفجر'), findsWidgets);
    expect(find.text('الإعدادات'), findsOneWidget);
    expect(find.text('Fajr'), findsNothing);
    expect(
      Directionality.of(tester.element(find.text('الإعدادات'))),
      TextDirection.rtl,
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Settings switches language and hides the duplicate Adhan', (
    tester,
  ) async {
    await show(tester, const SettingsScreen(), {
      ..._location,
      'adhan_file_fajr': 'adhan_makkah.mp3',
    });
    expect(find.text('Makkah (default)'), findsNWidgets(5));
    expect(find.textContaining("phone's"), findsOneWidget);
    await tester.tap(find.text('العربية'));
    await tester.pumpAndSettle();
    expect(find.text('الإعدادات'), findsOneWidget);
    expect(find.text('طريقة الحساب'), findsOneWidget);
    expect(find.text('مكة (الافتراضي)'), findsNWidgets(5));
    expect(tester.takeException(), isNull);
  });

  for (final language in ['en', 'ar']) {
    testWidgets('month picker highlights the tapped month ($language)', (
      tester,
    ) async {
      await show(tester, const CalendarPage(), _location, language: language);
      final title = language == 'ar' ? 'تقويم الصلاة' : 'Prayer Calendar';
      expect(find.text(title), findsOneWidget);
      await tester.tap(find.textContaining(RegExp(r' 14\d\d$')));
      await tester.pumpAndSettle();
      final first = language == 'ar' ? 'محرم' : 'Muharram';
      final second = language == 'ar' ? 'صفر' : 'Safar';
      FontWeight? weight(String month) =>
          tester
              .widget<Text>(
                find.descendant(
                  of: find.byType(GridView),
                  matching: find.text(month),
                ),
              )
              .style
              ?.fontWeight;
      for (final month in [first, second]) {
        await tester.tap(
          find.descendant(
            of: find.byType(GridView),
            matching: find.text(month),
          ),
        );
        await tester.pump();
        expect(weight(month), FontWeight.bold);
      }
      expect(weight(first), FontWeight.normal);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Adhan notification uses the saved language', (tester) async {
    SharedPreferences.setMockInitialValues({languageKey: 'ar'});
    const channel = MethodChannel(
      'dexterous.com/flutter/local_notifications',
    );
    final messenger = tester.binding.defaultBinaryMessenger;
    MethodCall? shown;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'show') shown = call;
      return true;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await NotificationService().showAdhanNotification('Fajr', recording: null);
    expect(shown.toString(), contains('حان الآن وقت صلاة الفجر'));
    expect(shown.toString(), contains('adhan_sound_v1_adhan_default'));
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}
