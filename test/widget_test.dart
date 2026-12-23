// Smoke test for the actual app root widget (PrayerGuideApp), replacing the
// unmodified flutter-create template that referenced a nonexistent MyApp.

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:salat_time/main.dart';

void main() {
  testWidgets('PrayerGuideApp launches and shows the splash screen', (
    WidgetTester tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(const PrayerGuideApp());

    expect(find.text('Salat Time'), findsOneWidget);

    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Set up Salat Time'), findsOneWidget);
    await tester.ensureVisible(find.text('Continue to Home'));
    await tester.tap(find.text('Continue to Home'));
    await tester.pumpAndSettle();
    expect(find.text('Set up Salat Time'), findsNothing);
    expect(
      (await SharedPreferences.getInstance()).getBool('adhanSetupComplete'),
      isTrue,
    );
  });
}
