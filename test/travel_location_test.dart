import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salat_time/prayer_times_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('flutter.baseflow.com/geolocator');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const widget = MethodChannel('home_widget');
  setUp(() => messenger.setMockMethodCallHandler(widget, (_) async => true));
  tearDown(() {
    messenger.setMockMethodCallHandler(widget, null);
    messenger.setMockMethodCallHandler(channel, null);
  });

  Future<double> latitudeAfterOpening(String source, {bool gps = true}) async {
    SharedPreferences.setMockInitialValues({
      'lastLatitude': 33.89,
      'lastLongitude': 35.50,
      'lastLocationSource': source,
      'calculationMethod': 3,
    });
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method.endsWith('Permission')) return 2; // while in use
      if (!gps) throw PlatformException(code: 'unavailable');
      return {'latitude': 41.0, 'longitude': 29.0};
    });
    final provider = PrayerTimesProvider();
    addTearDown(provider.dispose);
    await provider.initializeLocation();
    return provider.savedCoordinates!.latitude;
  }

  test('a GPS location follows the traveller', () async {
    expect(await latitudeAfterOpening('gps'), 41.0);
  });
  test('a typed city is kept', () async {
    expect(await latitudeAfterOpening('address'), 33.89);
  });
  test('saved times remain when GPS fails', () async {
    expect(await latitudeAfterOpening('gps', gps: false), 33.89);
  });
}
