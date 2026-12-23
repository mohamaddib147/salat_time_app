import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';
import 'l10n.dart';
import 'services/prayer_time_scheduler.dart';
import 'services/prayer_schedule.dart';
import 'services/prayer_reminders.dart';
import 'services/ramadan_mode.dart';
import 'services/notification_service.dart';
import 'services/widget_data_service.dart';

const String _prefsKeyRecentLocations = 'recentLocations';
const String _prefsKeyIs24Hour = 'is24HourFormat';
const String _prefsKeyCalculationMethod = 'calculationMethod';
const String _prefsKeyLastSource = 'lastLocationSource';
const String _prefsKeyLastLat = 'lastLatitude';
const String _prefsKeyLastLon = 'lastLongitude';
const String _prefsKeyLastAddress = 'lastAddress';
const String _prefsKeyShowImsak = 'show_imsak';
const String _prefsKeyTimeOffset = 'timeOffsetMinutes';
// New: per-prayer offsets (JSON stored)
const String _prefsKeyPerPrayerOffsets = 'perPrayerOffsets';

const Map<int, String> calculationMethodsArabic = {
  1: 'جامعة العلوم الإسلامية، كراتشي',
  2: 'الجمعية الإسلامية لأمريكا الشمالية',
  3: 'رابطة العالم الإسلامي',
  4: 'جامعة أم القرى، مكة المكرمة',
  5: 'الهيئة المصرية العامة للمساحة',
  7: 'معهد الجيوفيزياء، جامعة طهران',
  8: 'منطقة الخليج',
  9: 'الكويت',
  10: 'قطر',
  11: 'المجلس الإسلامي في سنغافورة',
  12: 'اتحاد المنظمات الإسلامية في فرنسا',
  13: 'رئاسة الشؤون الدينية التركية',
  14: 'الإدارة الدينية لمسلمي روسيا',
  15: 'لجنة رؤية الهلال العالمية',
  16: 'دبي (غير رسمي)',
  0: 'الشيعة الاثنا عشرية',
  99: 'الرابطة الإسلامية في السويد',
};

const Map<int, String> calculationMethods = {
  1: 'University of Islamic Sciences, Karachi',
  2: 'Islamic Society of North America (ISNA)',
  3: 'Muslim World League (MWL)',
  4: 'Umm al-Qura University, Makkah',
  5: 'Egyptian General Authority of Survey',
  7: 'Institute of Geophysics, University of Tehran',
  8: 'Gulf Region',
  9: 'Kuwait',
  10: 'Qatar',
  11: 'Majlis Ugama Islam Singapura, Singapore',
  12: 'Union Organization islamic de France',
  13: 'Diyanet İşleri Başkanlığı, Turkey',
  14: 'Spiritual Administration of Muslims of Russia',
  15: 'Moonsighting Committee Worldwide',
  16: 'Dubai (unofficial)',
  0: 'Shia Ithna-Ansari',
  99: 'Islamiska Förbundet (Custom 14.7/13.7)',
};

// Order list removed; we restrict next-prayer logic to the five daily prayers only.

class PrayerTimesProvider extends ChangeNotifier {
  PrayerSchedule? _schedule;
  ({double latitude, double longitude})? get savedCoordinates {
    final schedule = _schedule;
    if (schedule == null) return null;
    return (latitude: schedule.latitude, longitude: schedule.longitude);
  }
  late final Future<void> ready;
  String? get locationLabel =>
      _lastUsedLocationSource == 'address' ? _lastUsedCity : null;
  bool _hanafi = false;
  bool get hanafi => _hanafi;
  int _locationRequest = 0;
  String? _errorMessage;
  bool _isLoading = false;
  List<String> _recentLocations = [];
  bool _is24HourFormat = false;
  int _calculationMethod = 2; // ISNA
  String? _lastUsedLocationSource;
  bool _methodChosen = true;
  String? _lastUsedCity;
  bool _showImsak = false;
  RamadanMode _ramadanMode = RamadanMode.auto;
  Timer? _nextPrayerTimer;
  String? _nextPrayerName;
  DateTime? _nextPrayerDateTime;
  // Deprecated single offset (kept for migration only)
  int _timeOffsetMinutes = 0;
  // New: per-prayer offsets map
  final Map<String, int> _prayerOffsets = {
    'Imsak': 0,
    'Fajr': 0,
    'Sunrise': 0,
    'Dhuhr': 0,
    'Asr': 0,
    'Maghrib': 0,
    'Isha': 0,
  };
  // Adhan/Notification settings
  bool _notificationsEnabled = true;
  // Per-prayer Adhan enable/disable
  final Map<String, bool> _adhanEnabled = {
    'Fajr': true,
    'Dhuhr': true,
    'Asr': true,
    'Maghrib': true,
    'Isha': true,
  };
  // Per-prayer Adhan file names (falling back to global default in AudioService)
  final Map<String, String?> _adhanFiles = {
    'Fajr': null,
    'Dhuhr': null,
    'Asr': null,
    'Maghrib': null,
    'Isha': null,
  };

  // Getters
  String? get errorMessage => _errorMessage;
  bool get isLoading => _isLoading;
  List<String> get recentLocations => _recentLocations;
  bool get is24HourFormat => _is24HourFormat;
  int get calculationMethod => _calculationMethod;

  /// False for people who set a location before the app asked for a method.
  bool get methodChosen => _methodChosen;
  bool get showImsak => _showImsak;
  RamadanMode get ramadanMode => _ramadanMode;
  String? get lastUsedLocationSource => _lastUsedLocationSource;
  String? get nextPrayerName => _nextPrayerName;
  DateTime? get nextPrayerDateTime => _nextPrayerDateTime;
  // New getters for per-prayer offsets
  Map<String, int> get prayerOffsets => Map.unmodifiable(_prayerOffsets);
  int getOffsetFor(String prayer) => _prayerOffsets[prayer] ?? 0;
  bool get notificationsEnabled => _notificationsEnabled;
  bool getAdhanEnabled(String prayer) => _adhanEnabled[prayer] ?? true;
  String? getAdhanFile(String prayer) => _adhanFiles[prayer];

  Map<int, String> get availableCalculationMethods =>
      trGlobal('en', 'ar') == 'ar'
          ? calculationMethodsArabic
          : calculationMethods;

  String formatTime(DateTime instant) => DateFormat(
    _is24HourFormat ? 'HH:mm' : 'h:mm a',
  ).format(instant.toLocal());

  PrayerTimesProvider() {
    ready = _loadPreferences();
  }

  @override
  void dispose() {
    _nextPrayerTimer?.cancel();
    super.dispose();
  }

  Future<void> fetchTimesByGps() async {
    final request = ++_locationRequest;
    try {
      _isLoading = true;
      _errorMessage = null;
      notifyListeners();
      // Request location permission
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (request != _locationRequest) return;
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _errorMessage = trGlobal(
          'Location permission denied. Choose a city in Settings.',
          'تم رفض إذن الموقع. اختر مدينة من الإعدادات.',
        );
        return;
      }
      Position? position;
      try {
        position = await Geolocator.getCurrentPosition().timeout(
          const Duration(seconds: 12),
        );
      } catch (_) {
        position = await Geolocator.getLastKnownPosition();
      }
      if (request != _locationRequest) return;
      if (position == null) {
        _errorMessage = trGlobal(
          'GPS is unavailable. Choose a city in Settings or retry.',
          'تعذر استخدام GPS. اختر مدينة من الإعدادات أو أعد المحاولة.',
        );
        return;
      }
      await _saveLocation(position.latitude, position.longitude, null);
    } catch (_) {
      if (request == _locationRequest) {
        _errorMessage = trGlobal(
          'Could not get your location.',
          'تعذر تحديد موقعك.',
        );
      }
    } finally {
      if (request == _locationRequest) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> _loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    _is24HourFormat = prefs.getBool(_prefsKeyIs24Hour) ?? false;
    _methodChosen = prefs.containsKey(_prefsKeyCalculationMethod);
    _calculationMethod = prefs.getInt(_prefsKeyCalculationMethod) ?? 2;
    _hanafi = prefs.getBool('hanafiAsr') ?? false;
    _showImsak = prefs.getBool(_prefsKeyShowImsak) ?? false;
    _ramadanMode = RamadanMode.fromPreference(prefs.getString('ramadanMode'));
    _recentLocations = prefs.getStringList(_prefsKeyRecentLocations) ?? [];
    _lastUsedLocationSource = prefs.getString(_prefsKeyLastSource);
    _lastUsedCity = prefs.getString(_prefsKeyLastAddress);
    _timeOffsetMinutes = prefs.getInt(_prefsKeyTimeOffset) ?? 0;
    _notificationsEnabled = prefs.getBool('notifications_enabled') ?? true;
    _reminderMinutes = reminderLeadMinutes(prefs);
    _disabledReminders.addAll(dailyPrayers.where(
      (prayer) => prefs.getBool(reminderEnabledKey(prayer)) == false,
    ));
    for (final p in ['Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha']) {
      _adhanEnabled[p] =
          prefs.getBool('adhan_enabled_${p.toLowerCase()}') ?? true;
      _adhanFiles[p] = prefs.getString('adhan_file_${p.toLowerCase()}');
    }

    // Load per-prayer offsets if available; otherwise migrate from old single offset
    final perPrayerJson = prefs.getString(_prefsKeyPerPrayerOffsets);
    if (perPrayerJson != null) {
      try {
        final Map<String, dynamic> decoded = jsonDecode(perPrayerJson);
        // Preserve known keys, default to 0 if missing
        for (final k in _prayerOffsets.keys) {
          final v = decoded[k];
          if (v is int) _prayerOffsets[k] = v;
          if (v is String) _prayerOffsets[k] = int.tryParse(v) ?? 0;
        }
      } catch (_) {
        // ignore parse errors, keep defaults
      }
    } else {
      // Migrate: apply old global offset to all prayers, then persist
      if (_timeOffsetMinutes != 0) {
        _prayerOffsets.updateAll((key, value) => _timeOffsetMinutes);
      }
      await prefs.setString(
        _prefsKeyPerPrayerOffsets,
        jsonEncode(_prayerOffsets),
      );
    }

    _schedule = PrayerSchedule.fromPreferences(prefs);
    if (_schedule != null) {
      await _refresh();
    } else {
      notifyListeners();
    }
  }

  Future<void> initializeLocation() async {
    await ready;
    // A GPS location is refreshed so travellers get the times where they are.
    // A city the user typed stays. Saved times remain if GPS fails.
    if (_isLoading) return;
    if (_schedule != null && _lastUsedLocationSource != 'gps') return;
    try {
      final permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.always ||
          permission == LocationPermission.whileInUse) {
        await fetchTimesByGps();
      }
    } catch (_) {
      // Devices without a location implementation can enter a city.
    }
  }

  // Deprecated: kept for API stability, no UI should call this anymore
  Future<void> setTimeOffsetMinutes(int minutes) async {
    final clamped = minutes.clamp(-60, 60);
    if (clamped == _timeOffsetMinutes) return;
    _timeOffsetMinutes = clamped;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_prefsKeyTimeOffset, _timeOffsetMinutes);
    notifyListeners();
  }

  // New: set per-prayer offset
  Future<void> setPrayerOffset(String prayer, int minutes) async {
    final clamped = minutes.clamp(-60, 60);
    if ((_prayerOffsets[prayer] ?? 0) == clamped) return;
    _prayerOffsets[prayer] = clamped;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _prefsKeyPerPrayerOffsets,
      jsonEncode(_prayerOffsets),
    );
    await _refresh();
  }

  // Notifications master toggle
  Future<void> setNotificationsEnabled(bool enabled) async {
    _notificationsEnabled = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('notifications_enabled', enabled);
    if (!enabled && defaultTargetPlatform == TargetPlatform.android) {
      await NotificationService().cancelAdhanNotification();
    }
    await _refresh();
  }

  int _reminderMinutes = 0;
  final _disabledReminders = <String>{};
  int get reminderMinutes => _reminderMinutes;
  bool reminderEnabled(String prayer) => !_disabledReminders.contains(prayer);

  Future<void> setReminderMinutes(int minutes) async {
    if (!reminderLeadOptions.contains(minutes) || _reminderMinutes == minutes) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(reminderLeadKey, minutes);
    _reminderMinutes = minutes;
    notifyListeners();
    await PrayerTimeScheduler.reschedule();
  }

  Future<void> setReminderEnabled(String prayer, bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(reminderEnabledKey(prayer), enabled);
    if (enabled) {
      _disabledReminders.remove(prayer);
    } else {
      _disabledReminders.add(prayer);
    }
    notifyListeners();
    await PrayerTimeScheduler.reschedule();
  }

  // Per-prayer Adhan toggle
  Future<void> setAdhanEnabled(String prayer, bool enabled) async {
    _adhanEnabled[prayer] = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('adhan_enabled_${prayer.toLowerCase()}', enabled);
    await _refresh();
  }

  // Per-prayer Adhan file
  Future<void> setAdhanFile(String prayer, String? fileName) async {
    _adhanFiles[prayer] = fileName;
    final prefs = await SharedPreferences.getInstance();
    if (fileName == null) {
      await prefs.remove('adhan_file_${prayer.toLowerCase()}');
    } else {
      await prefs.setString('adhan_file_${prayer.toLowerCase()}', fileName);
    }
    notifyListeners();
  }

  Future<void> fetchTimesByAddress(String address) async {
    address = address.trim();
    if (address.isEmpty) return;
    final request = ++_locationRequest;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
        'format': 'json',
        'q': address,
        'limit': '1',
      });
      final response = await http
          .get(uri, headers: {'User-Agent': 'SalatTimeApp/1.0'})
          .timeout(const Duration(seconds: 12));
      if (request != _locationRequest) return;
      if (response.statusCode != 200) throw const FormatException();
      final locations = jsonDecode(response.body) as List;
      if (locations.isEmpty) {
        _errorMessage = trGlobal(
          'City not found. Try another name.',
          'المدينة غير موجودة. جرّب اسماً آخر.',
        );
        return;
      }
      final result = locations.first;
      await _saveLocation(
        double.parse(result['lat']),
        double.parse(result['lon']),
        address,
      );
      if (!_recentLocations.contains(address)) {
        _recentLocations = [address, ..._recentLocations].take(5).toList();
        final prefs = await SharedPreferences.getInstance();
        await prefs.setStringList(_prefsKeyRecentLocations, _recentLocations);
      }
    } catch (_) {
      if (request == _locationRequest) {
        _errorMessage = trGlobal(
          'City search needs an internet connection. Please try again.',
          'البحث عن المدينة يحتاج إلى الإنترنت. حاول مرة أخرى.',
        );
      }
    } finally {
      if (request == _locationRequest) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> _saveLocation(
    double latitude,
    double longitude,
    String? address,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    _lastUsedLocationSource = address == null ? 'gps' : 'address';
    _lastUsedCity = address;
    await Future.wait([
      prefs.setDouble(_prefsKeyLastLat, latitude),
      prefs.setDouble(_prefsKeyLastLon, longitude),
      prefs.setString(_prefsKeyLastSource, _lastUsedLocationSource!),
      if (address != null)
        prefs.setString(_prefsKeyLastAddress, address)
      else
        prefs.remove(_prefsKeyLastAddress),
    ]);
    await _refresh();
  }

  Future<void> setCalculationMethod(int method) async {
    _calculationMethod = method;
    _methodChosen = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_prefsKeyCalculationMethod, method);
    await _refresh();
  }

  Future<void> setHanafi(bool value) async {
    _hanafi = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('hanafiAsr', value);
    await _refresh();
  }

  Future<void> _refresh() async {
    final prefs = await SharedPreferences.getInstance();
    _schedule = PrayerSchedule.fromPreferences(prefs);
    _calculateAndSetNextPrayer();
    notifyListeners();
    if (defaultTargetPlatform == TargetPlatform.android) {
      if (_schedule != null) await WidgetDataService.updateNextPrayerData();
      await PrayerTimeScheduler.reschedule();
    }
  }

  Map<String, DateTime>? getPrayerTimesForDate(DateTime date) {
    try {
      return _schedule?.day(date);
    } on ArgumentError {
      return null;
    }
  }

  Future<void> setRamadanMode(RamadanMode mode) async {
    await ready;
    final prefs = await SharedPreferences.getInstance();
    _ramadanMode = mode;
    notifyListeners();
    await prefs.setString('ramadanMode', mode.name);
  }

  Future<void> updateImsakVisibility(bool show) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefsKeyShowImsak, show);
    _showImsak = show;
    notifyListeners();
  }

  Future<void> toggleTimeFormat() async {
    final prefs = await SharedPreferences.getInstance();
    _is24HourFormat = !_is24HourFormat;
    await prefs.setBool(_prefsKeyIs24Hour, _is24HourFormat);
    notifyListeners();
    await WidgetDataService.updateNextPrayerData();
  }

  void _calculateAndSetNextPrayer() {
    _nextPrayerTimer?.cancel();
    final now = DateTime.now();
    try {
      final next = _schedule?.upcoming(now).firstOrNull;
      _nextPrayerName = next?.key;
      _nextPrayerDateTime = next?.value;
    } on ArgumentError {
      _nextPrayerName = null;
      _nextPrayerDateTime = null;
      _errorMessage = trGlobal(
        'Prayer times are unavailable for this location and date.',
        'أوقات الصلاة غير متاحة لهذا الموقع والتاريخ.',
      );
    }
    if (_nextPrayerDateTime != null) {
      var timeUntilNext =
          _nextPrayerDateTime!.difference(now) + const Duration(seconds: 2);
      if (timeUntilNext.isNegative) {
        timeUntilNext = const Duration(seconds: 30);
      }
      _nextPrayerTimer = Timer(timeUntilNext, () async {
        _calculateAndSetNextPrayer();
        notifyListeners();
      });
    }
  }
}
