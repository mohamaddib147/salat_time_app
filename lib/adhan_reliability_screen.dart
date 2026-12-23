import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'home_screen_new.dart';
import 'l10n.dart';
import 'prayer_times_provider.dart';
import 'services/permission_service.dart';
import 'services/prayer_calculator.dart';
import 'services/prayer_schedule.dart';
import 'services/prayer_time_scheduler.dart';
import 'widgets/app_background.dart';

const adhanSetupCompleteKey = 'adhanSetupComplete';

class AdhanReliabilityScreen extends StatefulWidget {
  const AdhanReliabilityScreen({super.key, this.onboarding = false});

  final bool onboarding;

  @override
  State<AdhanReliabilityScreen> createState() => _AdhanReliabilityScreenState();
}

class _AdhanReliabilityScreenState extends State<AdhanReliabilityScreen>
    with WidgetsBindingObserver {
  bool _arabic = false;
  bool _busy = false;
  bool? _notifications;
  bool? _exact;
  bool? _battery;
  bool _checkFailed = false;
  List<String> _history = [];
  Map<String, DateTime> _scheduled = {};
  String? _feedback;
  int? _method;

  String t(String english, String arabic) => _arabic ? arabic : english;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadLanguage();
    if (widget.onboarding) _loadMethod();
    _refresh();
  }

  Future<void> _loadLanguage() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) setState(() => _arabic = savedLanguage(prefs) == 'ar');
  }

  Future<void> _loadMethod() async {
    final provider = context.read<PrayerTimesProvider>();
    await provider.ready;
    final method =
        provider.methodChosen
            ? provider.calculationMethod
            : suggestedMethod(await PermissionService.country());
    if (mounted) setState(() => _method ??= method);
  }

  // Saved before the location so the first alarms use the chosen method.
  Future<void> _saveMethod() async {
    final method = _method;
    if (method == null) return;
    final provider = context.read<PrayerTimesProvider>();
    await provider.ready;
    await provider.setCalculationMethod(method);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final android = PermissionService.isAndroid;
      final notifications =
          android && await PermissionService.notificationsAllowed();
      final exact = android && await PermissionService.exactAlarmsAllowed();
      final battery = android && await PermissionService.batteryExempt();
      if (_exact != null && exact != _exact && android) {
        await PrayerTimeScheduler.reschedule();
        await PrayerTimeScheduler.scheduleDailyReschedule();
      }
      await prefs.reload();
      final now = DateTime.now();
      final scheduled = <String, DateTime>{};
      for (final name in dailyPrayers) {
        final millis = prefs.getInt(scheduledPrayerKey(name));
        if (millis == null) continue;
        final at = DateTime.fromMillisecondsSinceEpoch(millis);
        if (DateUtils.isSameDay(at, now) && at.isAfter(now)) {
          scheduled[name] = at;
        }
      }
      if (!mounted) return;
      setState(() {
        _notifications = notifications;
        _exact = exact;
        _battery = battery;
        _checkFailed = false;
        _history = prefs.getStringList(alarmEventsKey) ?? [];
        _scheduled = scheduled;
      });
    } catch (_) {
      if (mounted) setState(() => _checkFailed = true);
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              _feedback = t(
                'The action could not complete. Try again.',
                'تعذر إكمال الإجراء. حاول مرة أخرى.',
              ),
        );
      }
    } finally {
      await _refresh();
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _finish() async {
    await _saveMethod();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(adhanSetupCompleteKey, true);
    if (!mounted) return;
    Navigator.of(
      context,
    ).pushReplacement(MaterialPageRoute(builder: (_) => const HomeScreen()));
  }

  Future<void> _testAdhan() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final name =
        dailyPrayers
            .where((name) => prayerAlertEnabled(prefs, name))
            .firstOrNull;
    final scheduled =
        name != null &&
        await PrayerTimeScheduler.scheduleTestAlarm(prayerName: name);
    if (!mounted) return;
    setState(() {
      _feedback =
          name == null
              ? t(
                'Enable Adhan and at least one prayer to run a test.',
                'فعّل الأذان لصلاة واحدة على الأقل لإجراء الاختبار.',
              )
              : scheduled
              ? t(
                'Test scheduled for one minute from now.',
                'سيعمل أذان الاختبار بعد دقيقة.',
              )
              : t(
                'The test alarm could not be scheduled.',
                'تعذرت جدولة أذان الاختبار.',
              );
    });
  }

  String _prayer(String name) {
    if (!_arabic) return name;
    return switch (name) {
      'Fajr' => 'الفجر',
      'Dhuhr' => 'الظهر',
      'Asr' => 'العصر',
      'Maghrib' => 'المغرب',
      'Isha' => 'العشاء',
      'Test' => 'اختبار',
      _ => name,
    };
  }

  Widget _check(
    String title,
    bool? ok,
    String explanation, {
    String? button,
    Future<void> Function()? action,
  }) {
    final theme = Theme.of(context);
    return Card(
      child: ListTile(
        leading: Icon(
          ok == null
              ? Icons.info_outline
              : ok
              ? Icons.check_circle_outline
              : Icons.warning_amber,
          color:
              ok == false ? theme.colorScheme.error : theme.colorScheme.primary,
        ),
        title: Text(title),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(explanation),
            if (ok == false && action != null)
              TextButton(
                onPressed: _busy ? null : () => _run(action),
                child: Text(button!),
              ),
          ],
        ),
      ),
    );
  }

  ListTile? _event(String entry) {
    final parts = entry.split('|');
    if (parts.length != 4) return null;
    final millis = int.tryParse(parts[0]);
    if (millis == null) return null;
    final time = DateFormat(
      'MM/dd HH:mm',
    ).format(DateTime.fromMillisecondsSinceEpoch(millis));
    final event = switch (parts[1]) {
      'scheduled' => t('Scheduled', 'تمت الجدولة'),
      'fired' => t('Notification sent', 'تم إرسال الإشعار'),
      _ => t('Skipped', 'تم التخطي'),
    };
    final reason = switch (parts[3]) {
      'muted' => t('Adhan muted', 'الأذان مكتوم'),
      'notifications' => t('Notifications blocked', 'الإشعارات محظورة'),
      'location' => t('No prayer time available', 'وقت الصلاة غير متاح'),
      'failed' => t('Android or app error', 'خطأ في أندرويد أو التطبيق'),
      _ => '',
    };
    return ListTile(
      dense: true,
      title: Text('${_prayer(parts[2])} · $event'),
      subtitle: Text(reason.isEmpty ? time : '$time · $reason'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final android = PermissionService.isAndroid;
    final loading = !_checkFailed && _notifications == null && android;
    final title =
        widget.onboarding
            ? t('Set up Salat Time', 'إعداد مواقيت الصلاة')
            : t('Adhan reliability', 'التحقق من عمل الأذان');
    return Directionality(
      textDirection: _arabic ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(title: Text(title)),
        body: AppBackground(
          child: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: false, label: Text('English')),
                      ButtonSegment(value: true, label: Text('العربية')),
                    ],
                    selected: {_arabic},
                    onSelectionChanged: (selection) async {
                      setState(() {
                        _arabic = selection.first;
                        _feedback = null;
                      });
                      await setAppLanguage(selection.first ? 'ar' : 'en');
                    },
                  ),
                ),
                if (widget.onboarding) ...[
                  const SizedBox(height: 16),
                  Text(
                    t(
                      'Set up prayer alerts now or do it later in Settings.',
                      'اضبط تنبيهات الصلاة الآن أو لاحقاً من الإعدادات.',
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (_method != null)
                    DropdownButtonFormField<int>(
                      initialValue: _method,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: t('Calculation method', 'طريقة الحساب'),
                        helperText: t(
                          'Suggested for your country. Check that it matches your local mosque.',
                          'مقترحة حسب بلدك. تأكد من مطابقتها لمسجدك.',
                        ),
                        helperMaxLines: 2,
                      ),
                      items: [
                        for (final entry
                            in (_arabic
                                    ? calculationMethodsArabic
                                    : calculationMethods)
                                .entries)
                          DropdownMenuItem(
                            value: entry.key,
                            child: Text(
                              entry.value,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (value) => setState(() => _method = value),
                    ),
                ],
                const SizedBox(height: 12),
                if (!android)
                  Text(
                    t(
                      'These checks are available on Android.',
                      'تتوفر هذه الفحوصات على أندرويد.',
                    ),
                  )
                else if (loading)
                  const Center(child: CircularProgressIndicator())
                else if (_checkFailed)
                  OutlinedButton(
                    onPressed: _refresh,
                    child: Text(
                      t(
                        'Could not read Android settings. Try again.',
                        'تعذرت قراءة إعدادات أندرويد. حاول مرة أخرى.',
                      ),
                    ),
                  )
                else ...[
                  _check(
                    t('Notifications', 'الإشعارات'),
                    _notifications,
                    _notifications == true
                        ? t('Allowed', 'مسموح بها')
                        : t(
                          'Allow notifications to hear the Adhan.',
                          'اسمح بالإشعارات لسماع الأذان.',
                        ),
                    button: t('Allow notifications', 'السماح بالإشعارات'),
                    action: PermissionService.enableNotifications,
                  ),
                  _check(
                    t('Exact alarms', 'التنبيهات الدقيقة'),
                    _exact,
                    _exact == true
                        ? t('Allowed', 'مسموح بها')
                        : t(
                          'Without exact access, Android may deliver the Adhan late.',
                          'قد يؤخر أندرويد الأذان دون السماح بالتنبيهات الدقيقة.',
                        ),
                    button: t(
                      'Open alarms & reminders',
                      'فتح التنبيهات والتذكيرات',
                    ),
                    action: PermissionService.openExactAlarms,
                  ),
                  _check(
                    t('Battery optimisation', 'تحسين استخدام البطارية'),
                    _battery,
                    _battery == true
                        ? t('Unrestricted', 'غير مقيّد')
                        : t(
                          'Battery optimisation may delay alerts. In App info, open Battery.',
                          'قد يؤخر تحسين البطارية التنبيهات. افتح البطارية من معلومات التطبيق.',
                        ),
                    button: t(
                      'Open app battery settings',
                      'فتح إعدادات بطارية التطبيق',
                    ),
                    action: PermissionService.openBatterySettings,
                  ),
                ],
                if (widget.onboarding) ...[
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed:
                        _busy
                            ? null
                            : () => _run(() async {
                              final provider =
                                  context.read<PrayerTimesProvider>();
                              await _saveMethod();
                              await provider.fetchTimesByGps();
                              if (mounted && provider.errorMessage != null) {
                                setState(
                                  () =>
                                      _feedback = t(
                                        'Location is unavailable. You can enter a city in Settings.',
                                        'الموقع غير متاح. يمكنك إدخال المدينة من الإعدادات.',
                                      ),
                                );
                              } else {
                                await _finish();
                              }
                            }),
                    child: Text(t('Use my location', 'استخدام موقعي')),
                  ),
                  TextButton(
                    onPressed: _busy ? null : () => _run(_finish),
                    child: Text(t('Continue to Home', 'المتابعة إلى الرئيسية')),
                  ),
                ] else if (android) ...[
                  _check(
                    t('Today’s remaining Adhans', 'الأذان المتبقي اليوم'),
                    _scheduled.isNotEmpty,
                    _scheduled.isEmpty
                        ? t(
                          'No more alarms recorded today. Check your location and Adhan settings.',
                          'لا توجد تنبيهات أخرى مسجلة اليوم. تحقق من الموقع وإعدادات الأذان.',
                        )
                        : _scheduled.entries
                            .map(
                              (entry) =>
                                  '${_prayer(entry.key)} · ${DateFormat('HH:mm').format(entry.value)}',
                            )
                            .join('\n'),
                    button: t('Refresh schedule', 'تحديث الجدول'),
                    action: PrayerTimeScheduler.reschedule,
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed:
                        _busy ||
                                _checkFailed ||
                                _notifications != true ||
                                _exact != true
                            ? null
                            : () => _run(_testAdhan),
                    child: Text(
                      t('Test Adhan in 1 minute', 'اختبار الأذان بعد دقيقة'),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    t('Recent alarm events', 'أحداث التنبيهات الأخيرة'),
                    style: theme.textTheme.titleMedium,
                  ),
                  if (_history.isEmpty)
                    Text(
                      t(
                        'No alarm events recorded yet.',
                        'لم تُسجَّل أحداث تنبيه بعد.',
                      ),
                    ),
                  ..._history.map(_event).nonNulls,
                ],
                if (_feedback != null)
                  Semantics(liveRegion: true, child: Text(_feedback!)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
