import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salat_time/adhan_reliability_screen.dart';
import 'package:salat_time/services/prayer_time_scheduler.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
    'shows saved alarm events and updates notification access on resume',
    (tester) async {
      final now = DateTime.now();
      SharedPreferences.setMockInitialValues({
        'adhanSetupLanguage': 'en',
        alarmEventsKey: ['${now.millisecondsSinceEpoch}|skipped|Fajr|muted'],
      });
      const settings = MethodChannel('salat_time/adhan_settings');
      const notifications = MethodChannel(
        'dexterous.com/flutter/local_notifications',
      );
      final messenger = tester.binding.defaultBinaryMessenger;
      var allowed = false;
      messenger.setMockMethodCallHandler(settings, (_) async => false);
      messenger.setMockMethodCallHandler(notifications, (_) async => allowed);
      addTearDown(() {
        messenger.setMockMethodCallHandler(settings, null);
        messenger.setMockMethodCallHandler(notifications, null);
      });

      await tester.binding.setSurfaceSize(const Size(900, 1500));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        const MaterialApp(home: AdhanReliabilityScreen()),
      );
      await tester.pumpAndSettle();
      expect(find.text('Allow notifications'), findsOneWidget);
      expect(find.text('Fajr · Skipped'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Test Adhan in 1 minute'),
            )
            .onPressed,
        isNull,
      );

      allowed = true;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.text('Allow notifications'), findsNothing);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Test Adhan in 1 minute'),
            )
            .onPressed,
        isNotNull,
      );

      await tester.tap(find.text('العربية'));
      await tester.pumpAndSettle();
      final heading = find.text('التحقق من عمل الأذان');
      expect(heading, findsOneWidget);
      expect(Directionality.of(tester.element(heading)), TextDirection.rtl);
      expect(
        (await SharedPreferences.getInstance()).getString('adhanSetupLanguage'),
        'ar',
      );
    },
  );
}
