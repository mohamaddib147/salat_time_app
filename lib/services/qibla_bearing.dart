import 'dart:math' as math;

import 'package:adhan/adhan.dart';

typedef QiblaLocation = ({double latitude, double longitude});

double signedHeadingDelta(double target, double heading) =>
    (target - heading + 180) % 360 - 180;

({double bearing, double distanceKm}) qiblaFor(QiblaLocation location) {
  const radians = math.pi / 180;
  final kaaba = Qibla.MAKKAH;
  final latitude = location.latitude * radians;
  final destinationLatitude = kaaba.latitude * radians;
  final halfLatDifference = (destinationLatitude - latitude) / 2;
  final halfLonDifference =
      (kaaba.longitude - location.longitude) * radians / 2;
  final a =
      math.pow(math.sin(halfLatDifference), 2) +
      math.cos(latitude) *
          math.cos(destinationLatitude) *
          math.pow(math.sin(halfLonDifference), 2);
  return (
    bearing:
        Qibla(Coordinates(location.latitude, location.longitude)).direction,
    distanceKm: 12742 * math.asin(math.sqrt(a.clamp(0, 1))),
  );
}
