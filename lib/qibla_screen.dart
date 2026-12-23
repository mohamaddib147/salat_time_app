import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'l10n.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'prayer_times_provider.dart';
import 'services/qibla_bearing.dart';
import 'settings_screen.dart';
import 'widgets/app_background.dart';

final qiblaRouteObserver = RouteObserver<ModalRoute<dynamic>>();

enum _CompassStatus {
  waiting,
  noSensor,
  unavailable,
  inaccurate,
  tilted,
  turning,
  aligned,
}

class QiblaScreen extends StatefulWidget {
  const QiblaScreen({super.key, this.readings});

  final Stream<dynamic> Function(QiblaLocation)? readings;

  @override
  State<QiblaScreen> createState() => _QiblaScreenState();
}

class _QiblaScreenState extends State<QiblaScreen>
    with RouteAware, WidgetsBindingObserver {
  static const _channel = EventChannel('salat_time/qibla_heading');
  PrayerTimesProvider? _provider;
  StreamSubscription<dynamic>? _subscription;
  QiblaLocation? _activeLocation;
  ModalRoute<dynamic>? _route;
  Timer? _watchdog;
  final _steady = Stopwatch();
  int _generation = 0;
  bool _visible = true;
  bool _foreground = true;
  bool _arabic = false;
  bool _alignmentConfirmed = false;
  bool _permissionBlocked = false;
  double? _heading;
  String? _pauseReason;
  _CompassStatus _status = _CompassStatus.waiting;

  String tr(String english, String arabic) => _arabic ? arabic : english;
  String number(num value) =>
      NumberFormat.decimalPattern(_arabic ? 'ar' : 'en').format(value);
  bool get _onAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  void initState() {
    super.initState();
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _foreground = lifecycle == null || lifecycle == AppLifecycleState.resumed;
    WidgetsBinding.instance.addObserver(this);
    _restoreLanguage();
  }

  Future<void> _restoreLanguage() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() => _arabic = savedLanguage(prefs) == 'ar');
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route != _route) {
      qiblaRouteObserver.unsubscribe(this);
      _route = route;
      if (route != null) qiblaRouteObserver.subscribe(this, route);
    }
    if (_provider == null) {
      _provider = context.read<PrayerTimesProvider>();
      _provider!.addListener(_locationChanged);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _syncStream();
      });
    }
  }

  void _locationChanged() {
    if (!mounted) return;
    setState(() {});
    _syncStream();
  }

  @override
  void didPushNext() {
    _visible = false;
    _syncStream();
  }

  @override
  void didPopNext() {
    _visible = true;
    _syncStream();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _syncStream();
  }

  @override
  void dispose() {
    _generation++;
    _watchdog?.cancel();
    unawaited(_subscription?.cancel());
    _provider?.removeListener(_locationChanged);
    qiblaRouteObserver.unsubscribe(this);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _syncStream() async {
    final saved = _provider?.savedCoordinates;
    final live =
        saved != null &&
        _provider?.locationLabel == null &&
        qiblaFor(saved).distanceKm >= 0.05;
    final wanted = _visible && _foreground && live ? saved : null;
    if (_activeLocation == wanted) return;
    _activeLocation = wanted;
    final generation = ++_generation;
    final previous = _subscription;
    _subscription = null;
    _watchdog?.cancel();
    _clearAlignment();
    _heading = null;
    _status = _CompassStatus.waiting;
    await previous?.cancel();
    if (!mounted || generation != _generation || wanted == null) return;
    setState(() {});
    if (!_onAndroid && widget.readings == null) {
      _setUnavailable(_CompassStatus.noSensor);
      return;
    }

    _armWatchdog();
    final stream =
        widget.readings?.call(wanted) ??
        _channel.receiveBroadcastStream({
          'latitude': wanted.latitude,
          'longitude': wanted.longitude,
        });
    final bearing = qiblaFor(wanted).bearing;
    _subscription = stream.listen(
      (event) {
        if (mounted && generation == _generation) _read(event, bearing);
      },
      onError: (Object _) {
        if (mounted && generation == _generation) {
          _setUnavailable(_CompassStatus.unavailable);
        }
      },
      onDone: () {
        if (mounted &&
            generation == _generation &&
            _status != _CompassStatus.noSensor) {
          _setUnavailable(_CompassStatus.unavailable);
        }
      },
    );
  }

  void _clearAlignment() {
    _steady.stop();
    _steady.reset();
    _alignmentConfirmed = false;
  }

  void _setUnavailable(_CompassStatus status) {
    _watchdog?.cancel();
    _clearAlignment();
    setState(() {
      _heading = null;
      _status = status;
    });
  }

  void _armWatchdog() {
    _watchdog?.cancel();
    _watchdog = Timer(const Duration(seconds: 3), () {
      if (mounted) _setUnavailable(_CompassStatus.unavailable);
    });
  }

  void _read(dynamic event, double bearing) {
    if (event is! Map) return;
    switch (event['status']) {
      case 'noSensor':
        _setUnavailable(_CompassStatus.noSensor);
        return;
      case 'unavailable':
        _setUnavailable(_CompassStatus.unavailable);
        return;
    }
    final reading = event['heading'];
    if (reading is! num || !reading.isFinite) return;
    _armWatchdog();
    final flat = event['flat'] == true;
    if (!flat || event['reliable'] != true) {
      _clearAlignment();
      setState(() {
        _heading = null;
        _status = flat ? _CompassStatus.inaccurate : _CompassStatus.tilted;
        _pauseReason = event['pauseReason'] as String?;
      });
      return;
    }
    final raw = reading.toDouble() % 360;
    final display =
        _heading == null
            ? raw
            : (_heading! + signedHeadingDelta(raw, _heading!) * 0.65) % 360;
    final error = signedHeadingDelta(bearing, raw).abs();
    var next = _CompassStatus.turning;
    if (error <= 3 && signedHeadingDelta(bearing, display).abs() <= 3) {
      if (!_steady.isRunning) _steady.start();
      if (_steady.elapsedMilliseconds >= 450) {
        next = _CompassStatus.aligned;
        if (!_alignmentConfirmed) {
          _alignmentConfirmed = true;
          unawaited(HapticFeedback.selectionClick());
        }
      }
    } else {
      _steady.stop();
      _steady.reset();
      if (error > 6) _alignmentConfirmed = false;
    }
    setState(() {
      _heading = display;
      _status = next;
    });
  }

  Future<void> _useLocation() async {
    final source = _provider!;
    await source.fetchTimesByGps();
    if (!mounted) return;
    try {
      final permission = await Geolocator.checkPermission();
      if (mounted) {
        setState(
          () =>
              _permissionBlocked =
                  permission == LocationPermission.deniedForever,
        );
      }
    } catch (_) {
      // The shared location provider already reports unavailable location.
    }
  }

  Future<void> _chooseCity() => Navigator.of(
    context,
  ).push<void>(MaterialPageRoute(builder: (_) => const SettingsScreen()));

  Future<void> _calibrate() => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    useSafeArea: true,
    isScrollControlled: true,
    builder:
        (context) => Directionality(
          textDirection: _arabic ? TextDirection.rtl : TextDirection.ltr,
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    tr('Calibrate compass', 'معايرة البوصلة'),
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 16),
                  Card(
                    child: SizedBox(
                      height: 108,
                      child: Center(
                        child: Icon(
                          Icons.all_inclusive,
                          size: 75,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.threesixty),
                    title: Text(
                      tr(
                        'Move the phone in a figure eight several times.',
                        'حرّك الهاتف على شكل الرقم ثمانية عدة مرات.',
                      ),
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.sensors_off),
                    title: Text(
                      tr(
                        'Move away from metal and magnetic cases.',
                        'ابتعد عن المعادن والأغطية المغناطيسية.',
                      ),
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.stay_current_portrait),
                    title: Text(
                      tr(
                        'Then hold the phone flat with the screen facing up.',
                        'ثم أمسك الهاتف بشكل أفقي والشاشة إلى الأعلى.',
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  FilledButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(tr('Return to compass', 'العودة إلى البوصلة')),
                  ),
                ],
              ),
            ),
          ),
        ),
  );

  Future<void> _locationOptions() async {
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder:
          (context) => Directionality(
            textDirection: _arabic ? TextDirection.rtl : TextDirection.ltr,
            child: SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    leading: const Icon(Icons.my_location),
                    title: Text(tr('Use my location', 'استخدام موقعي')),
                    onTap: () => Navigator.pop(context, 'gps'),
                  ),
                  ListTile(
                    leading: const Icon(Icons.location_city),
                    title: Text(tr('Choose a city', 'اختيار مدينة')),
                    onTap: () => Navigator.pop(context, 'city'),
                  ),
                ],
              ),
            ),
          ),
    );
    if (!mounted) return;
    if (action == 'gps') await _useLocation();
    if (action == 'city') await _chooseCity();
  }

  String _statusLabel(bool manual, bool close, double? turn) {
    if (close) return tr('Near the Kaaba', 'بالقرب من الكعبة');
    if (manual) return tr('City bearing', 'اتجاه القبلة من المدينة');
    return switch (_status) {
      _CompassStatus.waiting => tr('Waiting for compass', 'بانتظار البوصلة'),
      _CompassStatus.noSensor => tr(
        'Live compass unavailable',
        'البوصلة المباشرة غير متاحة',
      ),
      _CompassStatus.unavailable => tr(
        'Heading unavailable',
        'اتجاه الهاتف غير متاح',
      ),
      _CompassStatus.inaccurate => tr(
        'Low compass accuracy',
        'دقة البوصلة منخفضة',
      ),
      _CompassStatus.tilted => tr(
        'Hold your phone flat',
        'أمسك الهاتف بشكل أفقي',
      ),
      _CompassStatus.aligned => tr('Facing the Qibla', 'أنت باتجاه القبلة'),
      _CompassStatus.turning =>
        (turn ?? 0).abs() <= 3
            ? tr('Hold steady', 'ثبّت الهاتف')
            : (turn ?? 0) < 0
            ? tr('Turn left', 'استدر يساراً')
            : tr('Turn right', 'استدر يميناً'),
    };
  }

  String _guidance(bool manual, bool close) {
    if (close) {
      return tr(
        'Follow local directions to face the Kaaba.',
        'اتبع الإرشادات المحلية للتوجه نحو الكعبة.',
      );
    }
    if (manual) {
      return tr(
        'This north-up bearing is for your saved city. Use your device location for live direction.',
        'هذا الاتجاه من شمال مدينتك المحفوظة. استخدم موقع جهازك للحصول على اتجاه مباشر.',
      );
    }
    return switch (_status) {
      _CompassStatus.noSensor => tr(
        'A magnetometer is required for live direction. The Qibla bearing below is measured from true north.',
        'يتطلب الاتجاه المباشر مستشعر المجال المغناطيسي. زاوية القبلة أدناه محسوبة من الشمال الحقيقي.',
      ),
      _CompassStatus.unavailable => tr(
        'Waiting for a heading. The Qibla bearing below is measured from true north.',
        'بانتظار قراءة اتجاه الهاتف. زاوية القبلة أدناه محسوبة من الشمال الحقيقي.',
      ),
      _CompassStatus.inaccurate => switch (_pauseReason) {
        'field' => tr(
          'The magnetic field is outside the expected range. Unplug any charger and move away from metal or magnets.',
          'المجال المغناطيسي خارج النطاق المتوقع. افصل الشاحن وابتعد عن المعادن والمغناطيس.',
        ),
        'magnetometer' => tr(
          'The phone reports low magnetic sensor accuracy. Move away from metal, then calibrate the compass.',
          'دقة المستشعر المغناطيسي منخفضة بحسب الهاتف. ابتعد عن المعادن ثم عاير البوصلة.',
        ),
        'disagreement' => tr(
          'The two compass readings disagree. Hold the phone still and let them settle.',
          'تختلف قراءتا البوصلة. ثبّت الهاتف حتى تستقر القراءتان.',
        ),
        'uncertainty' => tr(
          'The phone reports high uncertainty in its heading. Hold it steady away from magnetic accessories.',
          'يشير الهاتف إلى أن قراءة الاتجاه غير دقيقة. ثبّته بعيداً عن الملحقات المغناطيسية.',
        ),
        _ => tr(
          'Live direction paused until compass accuracy improves.',
          'توقف الاتجاه المباشر مؤقتاً حتى تتحسن دقة البوصلة.',
        ),
      },
      _CompassStatus.tilted || _CompassStatus.waiting => tr(
        'Hold the phone flat with its screen facing up.',
        'أمسك الهاتف أفقياً والشاشة إلى الأعلى.',
      ),
      _CompassStatus.aligned => tr(
        'Keep the top of the phone facing this direction.',
        'أبقِ أعلى الهاتف موجّهاً في هذا الاتجاه.',
      ),
      _ => tr(
        'Hold the phone flat and align the gold needle with the top marker.',
        'أمسك الهاتف أفقياً وحاذِ الإبرة الذهبية مع العلامة العلوية.',
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final provider = _provider!;
    final location = provider.savedCoordinates;
    final qibla = location == null ? null : qiblaFor(location);
    final close = qibla != null && qibla.distanceKm < 0.05;
    final manual = provider.locationLabel != null;
    final bearing = close ? null : qibla?.bearing;
    final heading = manual || close ? null : _heading;
    final turn =
        bearing != null && heading != null
            ? signedHeadingDelta(bearing, heading)
            : null;
    final aligned = !manual && !close && _status == _CompassStatus.aligned;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final status = _statusLabel(manual, close, turn);
    final gold =
        theme.brightness == Brightness.dark
            ? colors.onSecondaryContainer
            : colors.secondary;

    return Directionality(
      textDirection: _arabic ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(
          title: Text(tr('Qibla', 'القبلة')),
          actions: [
            IconButton(
              icon: const Icon(Icons.translate),
              tooltip: tr('Switch to Arabic', 'التبديل إلى الإنجليزية'),
              onPressed: () async {
                setState(() => _arabic = !_arabic);
                await setAppLanguage(_arabic ? 'ar' : 'en');
              },
            ),
            IconButton(
              icon: const Icon(Icons.help_outline),
              tooltip: tr('Compass help', 'مساعدة البوصلة'),
              onPressed: _calibrate,
            ),
          ],
        ),
        body: AppBackground(
          child: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
              children: [
                if (location != null)
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.location_on_outlined),
                      title: Text(
                        provider.locationLabel ??
                            tr('Saved device location', 'موقع الجهاز المحفوظ'),
                      ),
                      subtitle: Text(
                        manual
                            ? tr('Saved city', 'مدينة محفوظة')
                            : tr(
                              'Coordinates from location services',
                              'إحداثيات من خدمات الموقع',
                            ),
                      ),
                      trailing: TextButton(
                        onPressed: provider.isLoading ? null : _locationOptions,
                        child: Text(tr('Change', 'تغيير')),
                      ),
                    ),
                  ),
                if (location != null) ...[
                  const SizedBox(height: 8),
                  Center(
                    child: Semantics(
                      liveRegion: true,
                      child: Chip(
                        avatar: Icon(
                          aligned
                              ? Icons.check_circle_outline
                              : Icons.explore_outlined,
                          color:
                              aligned
                                  ? colors.onSecondaryContainer
                                  : colors.primary,
                        ),
                        backgroundColor:
                            aligned
                                ? colors.secondaryContainer
                                : colors.surfaceContainerHigh,
                        label: Text(
                          status,
                          style:
                              aligned
                                  ? TextStyle(
                                    color: colors.onSecondaryContainer,
                                  )
                                  : null,
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Center(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final diameter = math.min(360.0, constraints.maxWidth);
                      return ExcludeSemantics(
                        child: SizedBox.square(
                          dimension: diameter,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: RadialGradient(
                                colors: [
                                  colors.surfaceContainerLowest,
                                  colors.surfaceContainerHigh,
                                ],
                              ),
                              border: Border.all(
                                width: 3,
                                color: aligned ? gold : colors.outlineVariant,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: (aligned ? gold : colors.shadow)
                                      .withValues(alpha: 0.16),
                                  blurRadius: 20,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                            ),
                            child: CustomPaint(
                              painter: _QiblaDial(
                                north: -(heading ?? 0),
                                needle: manual ? bearing : turn,
                                accent: gold,
                                outline: colors.outline,
                                textColor: colors.onSurface,
                                kaaba: colors.primaryContainer,
                                aligned: aligned,
                                live: heading != null,
                                arabic: _arabic,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 16),
                if (location == null)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            tr(
                              'Location needed for Qibla',
                              'الموقع مطلوب لتحديد القبلة',
                            ),
                            style: theme.textTheme.titleLarge,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            tr(
                              'Use your location or choose a city. The bearing is calculated on this device.',
                              'استخدم موقعك أو اختر مدينة. يتم حساب اتجاه القبلة على هذا الجهاز.',
                            ),
                          ),
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            onPressed: provider.isLoading ? null : _useLocation,
                            icon: const Icon(Icons.my_location),
                            label: Text(
                              provider.isLoading
                                  ? tr(
                                    'Finding location…',
                                    'جارٍ تحديد الموقع…',
                                  )
                                  : tr('Use my location', 'استخدام موقعي'),
                            ),
                          ),
                          TextButton(
                            onPressed: _chooseCity,
                            child: Text(tr('Choose a city', 'اختيار مدينة')),
                          ),
                        ],
                      ),
                    ),
                  )
                else ...[
                  Text(
                    _guidance(manual, close),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 12),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final width = (constraints.maxWidth - 8) / 2;
                      return Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _metric(
                            width,
                            tr('Qibla bearing', 'زاوية القبلة'),
                            bearing == null
                                ? '—'
                                : '${number(bearing.round() % 360)}°',
                            tr('From true north', 'من الشمال الحقيقي'),
                          ),
                          _metric(
                            width,
                            tr('Live heading', 'اتجاه الهاتف'),
                            heading == null
                                ? '—'
                                : '${number(heading.round() % 360)}°',
                            tr('From true north', 'من الشمال الحقيقي'),
                          ),
                          _metric(
                            width,
                            tr('Distance', 'المسافة'),
                            '${number(qibla!.distanceKm.round())} ${tr('km', 'كم')}',
                            tr('To the Kaaba', 'إلى الكعبة'),
                          ),
                        ],
                      );
                    },
                  ),
                  if (manual)
                    TextButton.icon(
                      onPressed: provider.isLoading ? null : _useLocation,
                      icon: const Icon(Icons.my_location),
                      label: Text(tr('Use my location', 'استخدام موقعي')),
                    ),
                  if (!manual && !close)
                    TextButton.icon(
                      onPressed: _calibrate,
                      icon: const Icon(Icons.sensors),
                      label: Text(tr('Calibrate compass', 'معايرة البوصلة')),
                    ),
                ],
                if (_permissionBlocked)
                  TextButton(
                    onPressed: Geolocator.openAppSettings,
                    child: Text(
                      tr('Open location permissions', 'فتح أذونات الموقع'),
                    ),
                  ),
                if (provider.errorMessage != null && !provider.isLoading)
                  Text(
                    tr(
                      provider.errorMessage!,
                      'تعذّر تحديث الموقع. حاول مرة أخرى أو اختر مدينة.',
                    ),
                    style: TextStyle(color: colors.error),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _metric(double width, String label, String value, String details) =>
      SizedBox(
        width: width,
        child: Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label),
                Text(
                  value,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(details, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
        ),
      );
}

class _QiblaDial extends CustomPainter {
  const _QiblaDial({
    required this.north,
    required this.needle,
    required this.accent,
    required this.outline,
    required this.textColor,
    required this.kaaba,
    required this.aligned,
    required this.live,
    required this.arabic,
  });

  final double north;
  final double? needle;
  final Color accent, outline, textColor, kaaba;
  final bool aligned, live, arabic;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    final line = Paint()..strokeCap = StrokeCap.round;
    Offset point(double angle, double distance) {
      final r = angle * math.pi / 180;
      return Offset(math.sin(r), -math.cos(r)) * distance + center;
    }

    for (var i = 0; i < 36; i++) {
      final angle = north + i * 10;
      canvas.drawLine(
        point(angle, radius * (i % 9 == 0 ? 0.83 : 0.87)),
        point(angle, radius * 0.93),
        line
          ..color = outline.withValues(alpha: i % 9 == 0 ? 0.75 : 0.4)
          ..strokeWidth = i % 9 == 0 ? 2 : 1,
      );
    }

    final labels = arabic ? ['ش', 'ق', 'ج', 'غ'] : ['N', 'E', 'S', 'W'];
    for (var i = 0; i < 4; i++) {
      final p = point(north + i * 90, radius * 0.72);
      final text = TextPainter(
        text: TextSpan(
          text: labels[i],
          style: TextStyle(
            color: i == 0 ? textColor : outline,
            fontSize: radius * 0.13,
            fontWeight: FontWeight.w700,
          ),
        ),
        textDirection: arabic ? TextDirection.rtl : TextDirection.ltr,
      )..layout();
      text.paint(canvas, p - Offset(text.width / 2, text.height / 2));
      text.dispose();
    }

    final direction = needle;
    if (direction != null) {
      canvas.drawLine(
        center,
        point(direction, radius * 0.48),
        line
          ..color = accent
          ..strokeWidth = aligned ? 8 : 6,
      );
      if (live) {
        canvas.drawLine(
          point(0, radius * 0.97),
          point(0, radius * 0.89),
          line
            ..color = aligned ? accent : textColor
            ..strokeWidth = 5,
        );
      }
    }
    final marker = direction == null ? center : point(direction, radius * 0.55);
    final side = radius * (direction == null ? 0.45 : 0.2);
    canvas.drawCircle(center, radius * 0.04, line..color = accent);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: marker, width: side, height: side),
        const Radius.circular(3),
      ),
      line..color = kaaba,
    );
    canvas.drawRect(
      Rect.fromCenter(
        center: marker.translate(0, -side * 0.22),
        width: side,
        height: side * 0.13,
      ),
      line..color = accent,
    );
  }

  @override
  bool shouldRepaint(_QiblaDial old) =>
      north != old.north ||
      needle != old.needle ||
      accent != old.accent ||
      outline != old.outline ||
      textColor != old.textColor ||
      kaaba != old.kaaba ||
      aligned != old.aligned ||
      live != old.live ||
      arabic != old.arabic;
}
