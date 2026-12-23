import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:salat_time/prayer_times_provider.dart';
import 'package:salat_time/services/ramadan_mode.dart';
import 'package:salat_time/widgets/next_prayer_hero_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('Auto follows the Hijri month and Always on works year-round', () {
    final firstDay = ramadanDay(DateTime(2025, 3, 1));
    expect(firstDay, 1);
    expect(ramadanDay(DateTime(2025, 3, 15)), 15);
    expect(ramadanDay(DateTime(2025, 4, 15)), isNull);
    expect(RamadanMode.auto.isActive(firstDay), isTrue);
    expect(RamadanMode.auto.isActive(null), isFalse);
    expect(RamadanMode.always.isActive(null), isTrue);
    expect(RamadanMode.off.isActive(firstDay), isFalse);
    expect(RamadanMode.fromPreference('unknown'), RamadanMode.auto);
  });

  test('each countdown rolls over at its scheduled prayer time', () {
    final today = _prayers(DateTime(2025, 3, 1));
    final tomorrow = _prayers(DateTime(2025, 3, 2));
    for (final (hour, suhoorDay, iftarDay) in [
      (4, today, today),
      (5, tomorrow, today),
      (12, tomorrow, today),
      (18, tomorrow, tomorrow),
      (21, tomorrow, tomorrow),
    ]) {
      final targets = ramadanCountdownTargets(DateTime(2025, 3, 1, hour), [
        today,
        tomorrow,
      ]);
      expect(targets.suhoorEnds, suhoorDay['Fajr']);
      expect(targets.iftar, iftarDay['Maghrib']);
    }
  });

  testWidgets('Home card follows Ramadan settings and persists the choice', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final provider = _TestPrayerTimesProvider();
    addTearDown(provider.dispose);
    await provider.ready;
    var now = DateTime(2025, 3, 15, 4);
    await tester.pumpWidget(
      ChangeNotifierProvider<PrayerTimesProvider>.value(
        value: provider,
        child: MaterialApp(
          home: Scaffold(body: NextPrayerHeroCard(now: () => now)),
        ),
      ),
    );
    expect(find.text('Day 15 of Ramadan'), findsOneWidget);
    expect(find.text('Suhoor ends (Fajr)'), findsOneWidget);
    expect(find.text('Iftar (Maghrib)'), findsOneWidget);
    expect(find.text('01:00:00'), findsOneWidget);

    now = DateTime(2025, 3, 15, 18);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Suhoor ends (Fajr) · Tomorrow'), findsOneWidget);
    expect(find.text('Iftar (Maghrib) · Tomorrow'), findsOneWidget);

    now = DateTime(2025, 3, 29, 21);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Ramadan countdowns complete'), findsOneWidget);
    expect(find.text('Iftar (Maghrib) · Tomorrow'), findsNothing);

    now = DateTime(2025, 4, 15, 4);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('NEXT PRAYER'), findsOneWidget);
    await provider.setRamadanMode(RamadanMode.always);
    await tester.pump();
    expect(find.text('Ramadan mode'), findsOneWidget);
    expect(find.text('Day 15 of Ramadan'), findsNothing);

    final restored = PrayerTimesProvider();
    addTearDown(restored.dispose);
    await restored.ready;
    expect(restored.ramadanMode, RamadanMode.always);

    await provider.setRamadanMode(RamadanMode.off);
    await tester.pump();
    expect(find.text('NEXT PRAYER'), findsOneWidget);
    expect(find.text('Iftar (Maghrib)'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

Map<String, DateTime> _prayers(DateTime date) => {
  'Fajr': DateTime(date.year, date.month, date.day, 5),
  'Maghrib': DateTime(date.year, date.month, date.day, 18),
};

class _TestPrayerTimesProvider extends PrayerTimesProvider {
  @override
  Map<String, DateTime> getPrayerTimesForDate(DateTime date) => _prayers(date);
}
