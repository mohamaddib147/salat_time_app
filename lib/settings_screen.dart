import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'prayer_times_provider.dart';
import 'l10n.dart';
import 'adhan_reliability_screen.dart';
import 'services/prayer_reminders.dart';
import 'services/ramadan_mode.dart';
import 'theme_provider.dart';
import 'widgets/app_background.dart';

// adhan_makkah.mp3 is the same recording as the default, so it is not listed.
const _adhanFiles = <String, (String, String)>{
  'adhan_default.mp3': ('Makkah (default)', 'مكة (الافتراضي)'),
  'adhan_fajr_zahrani.mp3': ('Fajr, Al-Zahrani', 'الفجر، الزهراني'),
  'adhan_madinah_archive.mp3': ('Madinah', 'المدينة المنورة'),
  'adhan_turkey.mp3': ('Turkey', 'تركيا'),
};

const _prayers = ['Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'];

// Kept in sync with pubspec.yaml's `version:` field (avoids adding a
// package_info_plus dependency just to read it at runtime).
const _appVersionLabel = 'v1.0.0 (Build 16)';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final TextEditingController _locationController = TextEditingController();

  @override
  void dispose() {
    _locationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Settings', 'الإعدادات'))),
      body: AppBackground(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            _sectionLabel(context, context.tr('LANGUAGE', 'اللغة')),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'en', label: Text('English')),
                ButtonSegment(value: 'ar', label: Text('العربية')),
              ],
              selected: {context.isArabic ? 'ar' : 'en'},
              onSelectionChanged: (set) => setAppLanguage(set.first),
            ),
            _sectionLabel(context, context.tr('APPEARANCE', 'المظهر')),
            _groupCard(context, children: [
              Consumer<AppThemeProvider>(
                builder: (context, theme, _) => Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(context.tr('Theme', 'السمة'), style: const TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 10),
                      SegmentedButton<ThemeMode>(
                        segments: [
                          ButtonSegment(value: ThemeMode.light, label: Text(context.tr('Light', 'فاتح')), icon: const Icon(Icons.light_mode)),
                          ButtonSegment(value: ThemeMode.dark, label: Text(context.tr('Dark', 'داكن')), icon: const Icon(Icons.dark_mode)),
                          ButtonSegment(value: ThemeMode.system, label: Text(context.tr('System', 'النظام')), icon: const Icon(Icons.brightness_auto)),
                        ],
                        selected: {theme.themeMode},
                        onSelectionChanged: (set) => theme.setThemeMode(set.first),
                      ),
                    ],
                  ),
                ),
              ),
              const Divider(height: 1),
              Consumer<PrayerTimesProvider>(
                builder: (context, provider, _) => SwitchListTile(
                  title: Text(context.tr('Time Format', 'صيغة الوقت')),
                  subtitle: Text(context.tr('Use 24-hour clock', 'استخدام نظام 24 ساعة')),
                  value: provider.is24HourFormat,
                  onChanged: (_) => provider.toggleTimeFormat(),
                ),
              ),
            ]),
            _sectionLabel(context, context.tr('LOCATION', 'الموقع')),
            _groupCard(context, children: [
              Consumer<PrayerTimesProvider>(
                builder: (context, provider, _) => SwitchListTile(
                  secondary: CircleAvatar(
                    backgroundColor: Theme.of(context).colorScheme.secondaryContainer,
                    child: Icon(Icons.my_location, color: Theme.of(context).colorScheme.onSecondaryContainer),
                  ),
                  title: Text(context.tr('Auto-detect Location', 'تحديد الموقع تلقائياً')),
                  subtitle: Text(provider.locationLabel == null
                      ? context.tr('Using device GPS', 'باستخدام GPS الجهاز')
                      : '${provider.locationLabel} · ${context.tr('Times shown in device time', 'الأوقات بتوقيت الجهاز')}'),
                  value: provider.lastUsedLocationSource == 'gps',
                  onChanged: (v) {
                    if (v) provider.fetchTimesByGps();
                  },
                ),
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.tr('Manual Entry', 'إدخال يدوي'), style: Theme.of(context).textTheme.labelMedium),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _locationController,
                      decoration: InputDecoration(
                        hintText: context.tr('Enter city name', 'أدخل اسم المدينة'),
                        errorText: context.watch<PrayerTimesProvider>().errorMessage,
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: IconButton(
                          icon: const Icon(Icons.arrow_forward),
                          tooltip: context.tr('Search city', 'البحث عن المدينة'),
                          onPressed: () {
                            if (_locationController.text.isNotEmpty) {
                              Provider.of<PrayerTimesProvider>(context, listen: false)
                                  .fetchTimesByAddress(_locationController.text);
                            }
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ]),
            _sectionLabel(context, context.tr('PRAYER TIMES & ADHAN', 'أوقات الصلاة والأذان')),
            _groupCard(context, children: [
              ListTile(
                leading: const Icon(Icons.notifications_active_outlined),
                title: Text(context.tr('Adhan reliability', 'التحقق من عمل الأذان')),
                subtitle: Text(context.tr('Permissions, test alert and recent events', 'الأذونات واختبار التنبيه والأحداث الأخيرة')),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => const AdhanReliabilityScreen(),
                )),
              ),
              const Divider(height: 1),
              Consumer<PrayerTimesProvider>(
                builder: (context, provider, _) => ListTile(
                  title: Text(context.tr('Calculation Method', 'طريقة الحساب')),
                  subtitle: Text(provider.availableCalculationMethods[provider.calculationMethod] ?? ''),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _showCalculationMethodPicker(context, provider),
                ),
              ),
              Consumer<PrayerTimesProvider>(
                builder: (context, provider, _) => SwitchListTile(
                  title: Text(context.tr('Hanafi Asr', 'العصر على المذهب الحنفي')),
                  subtitle: Text(provider.hanafi
                      ? context.tr('Double shadow length', 'ظل الشيء مثليه')
                      : context.tr('Standard shadow length', 'ظل الشيء مثله')),
                  value: provider.hanafi,
                  onChanged: provider.setHanafi,
                ),
              ),
              const Divider(height: 1),
              Consumer<PrayerTimesProvider>(
                builder: (context, provider, _) => ListTile(
                  title: Text(context.tr('Time Offsets', 'تعديل الأوقات')),
                  subtitle: Text(context.tr('Adjust individual prayer times', 'تعديل وقت كل صلاة')),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _showTimeOffsetsSheet(context, provider),
                ),
              ),
              const Divider(height: 1),
              Consumer<PrayerTimesProvider>(
                builder: (context, provider, _) => SwitchListTile(
                  title: Text(context.tr('Show Imsak Time', 'إظهار وقت الإمساك')),
                  subtitle: Text(context.tr(
                    '10 minutes before Fajr, on the main screen',
                    'قبل الفجر بعشر دقائق، في الشاشة الرئيسية',
                  )),
                  value: provider.showImsak,
                  onChanged: provider.updateImsakVisibility,
                ),
              ),
              const Divider(height: 1),
              Consumer<PrayerTimesProvider>(
                builder: (context, provider, _) => SwitchListTile(
                  title: Text(context.tr('Adhan Notifications', 'إشعارات الأذان')),
                  subtitle: Text(context.tr('Enable scheduled Adhan and prayer reminders', 'تفعيل الأذان المجدول وتذكيرات الصلاة')),
                  value: provider.notificationsEnabled,
                  onChanged: (v) => provider.setNotificationsEnabled(v),
                ),
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Text(context.tr('Individual Adhan Settings', 'أذان كل صلاة'), style: Theme.of(context).textTheme.labelMedium),
              ),
              Consumer<PrayerTimesProvider>(
                builder: (context, provider, _) {
                  return Column(
                    children: [
                      for (final p in _prayers) _adhanRow(context, provider, p),
                    ],
                  );
                },
              ),
              const SizedBox(height: 4),
            ]),
            _sectionLabel(context, context.tr('RAMADAN', 'رمضان')),
            _groupCard(context, children: [
              Consumer<PrayerTimesProvider>(
                builder: (context, provider, _) => ListTile(
                  title: Text(context.tr('Ramadan mode', 'وضع رمضان')),
                  subtitle: Text(context.tr('Suhoor and Iftar countdowns on Home', 'العد التنازلي للسحور والإفطار')),
                  trailing: DropdownButton<RamadanMode>(
                    value: provider.ramadanMode,
                    items: [
                      DropdownMenuItem(value: RamadanMode.auto, child: Text(context.tr('Auto', 'تلقائي'))),
                      DropdownMenuItem(value: RamadanMode.always, child: Text(context.tr('Always on', 'دائماً'))),
                      DropdownMenuItem(value: RamadanMode.off, child: Text(context.tr('Off', 'إيقاف'))),
                    ],
                    onChanged: (mode) {
                      if (mode != null) provider.setRamadanMode(mode);
                    },
                  ),
                ),
              ),
            ]),
            _sectionLabel(context, context.tr('PRAYER REMINDERS', 'تذكيرات الصلاة')),
            Consumer<PrayerTimesProvider>(
              builder: (context, provider, _) => _groupCard(context, children: [
                ListTile(
                  title: Text(context.tr('Before prayer', 'قبل الصلاة')),
                  subtitle: Text(context.tr("Uses your phone's notification sound", 'بصوت الإشعارات في هاتفك')),
                  trailing: DropdownButton<int>(
                    value: provider.reminderMinutes,
                    items: [
                      for (final minutes in reminderLeadOptions)
                        DropdownMenuItem(
                          value: minutes,
                          child: Text(minutes == 0
                              ? context.tr('Off', 'إيقاف')
                              : context.tr('$minutes min', '$minutes د')),
                        ),
                    ],
                    onChanged: (minutes) {
                      if (minutes != null) provider.setReminderMinutes(minutes);
                    },
                  ),
                ),
                if (provider.reminderMinutes > 0) ...[
                  if (!provider.notificationsEnabled)
                    ListTile(subtitle: Text(context.tr('Enable Adhan Notifications to receive reminders.', 'فعّل إشعارات الأذان لتصلك التذكيرات.'))),
                  for (final prayer in _prayers)
                    SwitchListTile(
                      title: Text(prayerLabel(prayer, arabic: context.isArabic)),
                      value: provider.reminderEnabled(prayer),
                      onChanged: (enabled) => provider.setReminderEnabled(prayer, enabled),
                    ),
                ],
              ]),
            ),
            const SizedBox(height: 24),
            Center(
              child: Text(
                _appVersionLabel,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.4),
                    ),
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  Widget _adhanRow(BuildContext context, PrayerTimesProvider provider, String prayer) {
    final enabled = provider.getAdhanEnabled(prayer);
    final saved = provider.getAdhanFile(prayer);
    final currentFile =
        _adhanFiles.containsKey(saved) ? saved! : _adhanFiles.keys.first;
    final icon = switch (prayer) {
      'Fajr' => Icons.brightness_2,
      'Dhuhr' => Icons.sunny,
      'Asr' => Icons.sunny_snowing,
      'Maghrib' => Icons.nights_stay_outlined,
      'Isha' => Icons.dark_mode,
      _ => Icons.access_time,
    };
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(
        children: [
          Icon(icon, size: 20, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6)),
          const SizedBox(width: 10),
          SizedBox(width: 64, child: Text(prayerLabel(prayer, arabic: context.isArabic), style: const TextStyle(fontWeight: FontWeight.w600))),
          Expanded(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: currentFile,
                isExpanded: true,
                items: [
                  for (final file in _adhanFiles.entries)
                    DropdownMenuItem(
                      value: file.key,
                      child: Text(context.tr(file.value.$1, file.value.$2), overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: enabled ? (v) { if (v != null) provider.setAdhanFile(prayer, v); } : null,
              ),
            ),
          ),
          IconButton(
            icon: Icon(enabled ? Icons.volume_up_outlined : Icons.volume_off_outlined),
            tooltip: enabled ? context.tr('Mute Adhan', 'كتم الأذان') : context.tr('Turn Adhan on', 'تفعيل الأذان'),
            color: enabled ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.4),
            onPressed: () => provider.setAdhanEnabled(prayer, !enabled),
          ),
        ],
      ),
    );
  }

  Future<void> _showCalculationMethodPicker(BuildContext context, PrayerTimesProvider provider) async {
    final methods = provider.availableCalculationMethods;
    await showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Text(context.tr('Calculation Method', 'طريقة الحساب'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
            ),
            for (final entry in methods.entries)
              RadioListTile<int>(
                title: Text(entry.value),
                value: entry.key,
                groupValue: provider.calculationMethod,
                onChanged: (v) {
                  if (v != null) provider.setCalculationMethod(v);
                  Navigator.pop(sheetContext);
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _showTimeOffsetsSheet(BuildContext context, PrayerTimesProvider provider) async {
    await showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.tr('Time Offsets (minutes)', 'تعديل الأوقات (بالدقائق)'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
              const SizedBox(height: 12),
              for (final p in _prayers) _offsetRow(context, provider, p),
            ],
          ),
        ),
      ),
    );
  }

  Widget _offsetRow(BuildContext context, PrayerTimesProvider provider, String prayer) {
    final value = provider.getOffsetFor(prayer);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        children: [
          SizedBox(
            width: 80,
            child: Text(prayerLabel(prayer, arabic: context.isArabic), style: TextStyle(fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.primary)),
          ),
          IconButton(
            icon: const Icon(Icons.remove_circle_outline),
            onPressed: () => provider.setPrayerOffset(prayer, value - 1),
          ),
          SizedBox(
            width: 70,
            child: TextFormField(
              initialValue: value.toString(),
              key: ValueKey('$prayer-$value'),
              textAlign: TextAlign.center,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                contentPadding: EdgeInsets.symmetric(vertical: 8),
              ),
              onFieldSubmitted: (v) {
                final n = int.tryParse(v) ?? 0;
                provider.setPrayerOffset(prayer, n);
              },
            ),
          ),
          IconButton(
            icon: const Icon(Icons.add_circle_outline),
            onPressed: () => provider.setPrayerOffset(prayer, value + 1),
          ),
          const SizedBox(width: 8),
          Text('(-60..+60)', style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.5))),
        ],
      ),
    );
  }

  Widget _sectionLabel(BuildContext context, String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.55),
              letterSpacing: 1.2,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }

  Widget _groupCard(BuildContext context, {required List<Widget> children}) {
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      child: Column(children: children),
    );
  }
}
