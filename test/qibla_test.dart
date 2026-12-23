import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:salat_time/prayer_times_provider.dart';
import 'package:salat_time/qibla_screen.dart';
import 'package:salat_time/services/qibla_bearing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  // Reference values from https://aladhan.com/qibla-api for these exact coordinates.
  const referenceCities = [
    ('Beirut', 33.8938, 35.5018, 161.88),
    ('London', 51.5072, -0.1276, 118.99),
    ('New York', 40.7128, -74.006, 58.48),
    ('Sydney', -33.8688, 151.2093, 277.50),
    ('Cape Town', -33.9249, 18.4241, 23.35),
    ('Buenos Aires', -34.6037, -58.3816, 76.27),
  ];
  for (final (city, lat, lon, bearing) in referenceCities) {
    test('$city bearing agrees with AlAdhan', () {
      final result = qiblaFor((latitude: lat, longitude: lon));
      expect(result.bearing, closeTo(bearing, 0.1));
      expect(result.distanceKm, greaterThan(0));
    });
  }

  test('turn direction uses the shortest arc across north', () {
    expect(signedHeadingDelta(2, 358), 4);
    expect(signedHeadingDelta(358, 2), -4);
  });

  Widget app({Stream<dynamic> Function(QiblaLocation)? readings}) =>
      ChangeNotifierProvider(
        create: (_) => PrayerTimesProvider(),
        child: MaterialApp(home: QiblaScreen(readings: readings)),
      );

  testWidgets('no location offers GPS and manual city selection', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    var subscribed = false;
    await tester.pumpWidget(
      app(
        readings: (_) {
          subscribed = true;
          return const Stream.empty();
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Location needed for Qibla'), findsOneWidget);
    expect(find.text('Use my location'), findsOneWidget);
    expect(find.text('Choose a city'), findsOneWidget);
    expect(subscribed, false);
  });

  testWidgets('no sensor keeps the true north bearing readable', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'lastLatitude': 33.8938,
      'lastLongitude': 35.5018,
      'lastLocationSource': 'gps',
      'adhanSetupLanguage': 'en',
    });
    tester.view.physicalSize = const Size(430, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      app(readings: (_) => Stream.value({'status': 'noSensor'})),
    );
    await tester.pumpAndSettle();
    expect(find.text('Live compass unavailable'), findsOneWidget);
    expect(find.text('162°'), findsOneWidget);
    expect(find.text('Facing the Qibla'), findsNothing);
    await tester.tap(find.byTooltip('Switch to Arabic'));
    await tester.pumpAndSettle();
    final title = find.text('القبلة');
    expect(title, findsOneWidget);
    expect(Directionality.of(tester.element(title)), TextDirection.rtl);
  });

  testWidgets('low accuracy cannot align and readings pause off-screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({
      'lastLatitude': 33.8938,
      'lastLongitude': 35.5018,
      'lastLocationSource': 'gps',
      'adhanSetupLanguage': 'en',
    });
    var starts = 0;
    var stops = 0;
    final sensor = StreamController<dynamic>.broadcast(
      onListen: () => starts++,
      onCancel: () => stops++,
    );
    addTearDown(sensor.close);
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => PrayerTimesProvider(),
        child: MaterialApp(
          navigatorObservers: [qiblaRouteObserver],
          home: QiblaScreen(readings: (_) => sensor.stream),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(starts, 1);
    sensor.add({
      'status': 'reading',
      'heading': 265.0,
      'flat': true,
      'reliable': true,
    });
    await tester.pumpAndSettle();
    expect(find.text('Turn left'), findsOneWidget);
    expect(find.text('265°'), findsOneWidget);
    sensor.add({
      'status': 'reading',
      'heading': 265.0,
      'flat': true,
      'reliable': false,
      'pauseReason': 'field',
    });
    await tester.pumpAndSettle();
    expect(find.text('Low compass accuracy'), findsOneWidget);
    expect(find.textContaining('magnetic field is outside'), findsOneWidget);
    expect(find.text('Facing the Qibla'), findsNothing);
    expect(find.text('Turn left'), findsNothing);
    expect(find.text('265°'), findsNothing);
    expect(find.text('162°'), findsOneWidget);
    sensor.add({
      'status': 'reading',
      'heading': 265.0,
      'flat': true,
      'reliable': true,
    });
    await tester.pumpAndSettle();
    expect(find.text('Turn left'), findsOneWidget);
    expect(find.textContaining('magnetic field is outside'), findsNothing);
    final navigator = Navigator.of(tester.element(find.byType(QiblaScreen)));
    unawaited(
      navigator.push<void>(MaterialPageRoute(builder: (_) => const Scaffold())),
    );
    await tester.pumpAndSettle();
    expect(stops, 1);
    navigator.pop();
    await tester.pumpAndSettle();
    expect(starts, 2);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(stops, 2);
  });
}
