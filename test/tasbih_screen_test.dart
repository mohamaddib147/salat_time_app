import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salat_time/tasbih_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const app = MaterialApp(home: TasbihScreen());

  testWidgets('saves custom dhikr and sends distinct opt-in Android pulses', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'tasbihSession': '{"mode":"single","phrase":0,"target":2,"total":0}',
    });
    const channel = MethodChannel('salat_time/dhikr_haptics');
    final pulses = <bool>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      if (call.method == 'pulse') pulses.add(call.arguments as bool);
      return null;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );

    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
    expect(find.text('Tasbih'), findsOneWidget);
    await tester.tap(find.text('ذكر'));
    await tester.pumpAndSettle();
    expect(
      find.widgetWithText(ChoiceChip, 'La ilaha illa Allah'),
      findsOneWidget,
    );
    final add = find.text('Add custom dhikr');
    await tester.ensureVisible(add);
    await tester.tap(add);
    await tester.pumpAndSettle();
    const custom = 'سبحان الله وبحمده';
    await tester.enterText(find.byType(TextFormField), custom);
    await tester.tap(find.text('Save dhikr'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apply & resume'));
    await tester.pumpAndSettle();
    expect(find.text(custom), findsOneWidget);
    await tester.tap(find.text('Tap to count'));
    await tester.tap(find.text('Tap to count'));
    await tester.pumpAndSettle();
    expect(pulses, [false, true]);
    await tester.tap(find.byTooltip('Turn haptics off'));
    await tester.tap(find.text('Tap to count'));
    await tester.pumpAndSettle();
    expect(pulses, [false, true]);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
    expect(find.text(custom), findsOneWidget);
    expect(find.text('1 / 2'), findsOneWidget);
  });

  testWidgets('free count can resume with no target', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
    await tester.tap(find.text('ذكر'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Free count'));
    await tester.tap(find.text('Free count'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apply & resume'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tap to count'));
    await tester.pumpAndSettle();
    expect(find.text('1'), findsOneWidget);
    expect(find.textContaining('Rounds completed'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
    expect(find.text('Free count'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
  });

  testWidgets(
    'guided phrases advance, undo crosses boundaries and progress restores',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(420, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(app);
      await tester.pumpAndSettle();

      final tap = find.text('Tap to count');
      for (var i = 0; i < 33; i++) {
        await tester.tap(tap);
      }
      await tester.pump();
      expect(find.text('33 / 33'), findsOneWidget);
      expect(find.text('Step complete'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Alhamdulillah'), findsOneWidget);
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(find.text('SubhanAllah'), findsOneWidget);
      expect(find.text('32 / 33'), findsOneWidget);

      for (var i = 0; i < 68; i++) {
        await tester.tap(tap);
      }
      await tester.pump();
      expect(find.text('34 / 34'), findsOneWidget);
      expect(find.text('Rounds completed · 1'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(app);
      await tester.pumpAndSettle();
      expect(find.text('0 / 33'), findsOneWidget);
      expect(find.text('Rounds completed · 1'), findsOneWidget);
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(find.text('Allahu Akbar'), findsOneWidget);
      expect(find.text('33 / 34'), findsOneWidget);
      expect(find.text('Rounds completed · 0'), findsOneWidget);
    },
  );

  testWidgets(
    'custom target validates and Arabic reset preserves completed rounds',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(420, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(app);
      await tester.pumpAndSettle();
      await tester.tap(find.text('ذكر'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Single dhikr'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Custom'));
      await tester.tap(find.text('Custom'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), '0');
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();
      expect(find.text('Enter a number from 1 to 9999.'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField), '٢');
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apply & resume'));
      await tester.pumpAndSettle();
      expect(find.text('0 / 2'), findsOneWidget);

      for (var i = 0; i < 3; i++) {
        await tester.tap(find.text('Tap to count'));
      }
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Switch to Arabic'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('إعادة ضبط'));
      await tester.pumpAndSettle();
      final heading = find.text('إعادة ضبط العداد؟');
      expect(Directionality.of(tester.element(heading)), TextDirection.rtl);
      await tester.tap(find.text('إعادة ضبط').last);
      await tester.pumpAndSettle();
      expect(find.text('٠ / ٢'), findsOneWidget);
      expect(find.text('الدورات المكتملة · ١'), findsOneWidget);
      expect(
        tester
            .widget<TextButton>(find.widgetWithText(TextButton, 'تراجع'))
            .onPressed,
        isNull,
      );
    },
  );
}
