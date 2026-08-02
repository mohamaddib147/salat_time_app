// Smoke test for the actual app root widget (PrayerGuideApp), replacing the
// unmodified flutter-create template that referenced a nonexistent MyApp.

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:salat_time/main.dart';

void main() {
  testWidgets('PrayerGuideApp launches and shows the splash screen', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(const PrayerGuideApp());

    expect(find.text('Salat Time'), findsOneWidget);

    // Let the splash screen's 3-second navigation timer fire so it doesn't
    // leak past the end of the test, without waiting on any network calls
    // the destination home screen may kick off (those are caught internally).
    await tester.pump(const Duration(seconds: 4));
  });
}
