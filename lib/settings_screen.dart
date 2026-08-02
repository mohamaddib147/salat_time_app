import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'prayer_times_provider.dart';
import 'theme_provider.dart';
import 'widgets/app_background.dart';

const _adhanFiles = <String>[
  'adhan_default.mp3',
  'adhan_fajr_zahrani.mp3',
  'adhan_madinah_archive.mp3',
  'adhan_makkah.mp3',
  'adhan_turkey.mp3',
];

const _prayers = ['Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'];

// Kept in sync with pubspec.yaml's `version:` field (avoids adding a
// package_info_plus dependency just to read it at runtime).
const _appVersionLabel = 'v1.0.0 (Build 1)';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _showImsak = false;
  final TextEditingController _locationController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  @override
  void dispose() {
    _locationController.dispose();
    super.dispose();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _showImsak = prefs.getBool('show_imsak') ?? false;
    });
  }

  Future<void> _toggleImsak(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('show_imsak', value);
    setState(() => _showImsak = value);
    if (mounted) {
      Provider.of<PrayerTimesProvider>(context, listen: false).updateImsakVisibility(value);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: AppBackground(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            _sectionLabel(context, 'APPEARANCE'),
            _groupCard(context, children: [
              Consumer<AppThemeProvider>(
                builder: (context, theme, _) => Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Theme', style: TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 10),
                      SegmentedButton<ThemeMode>(
                        segments: const [
                          ButtonSegment(value: ThemeMode.light, label: Text('Light'), icon: Icon(Icons.light_mode)),
                          ButtonSegment(value: ThemeMode.dark, label: Text('Dark'), icon: Icon(Icons.dark_mode)),
                          ButtonSegment(value: ThemeMode.system, label: Text('System'), icon: Icon(Icons.brightness_auto)),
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
                  title: const Text('Time Format'),
                  subtitle: const Text('Use 24-hour clock'),
                  value: provider.is24HourFormat,
                  onChanged: (_) => provider.toggleTimeFormat(),
                ),
              ),
            ]),
            _sectionLabel(context, 'LOCATION'),
            _groupCard(context, children: [
              Consumer<PrayerTimesProvider>(
                builder: (context, provider, _) => SwitchListTile(
                  secondary: CircleAvatar(
                    backgroundColor: Theme.of(context).colorScheme.secondaryContainer,
                    child: Icon(Icons.my_location, color: Theme.of(context).colorScheme.onSecondaryContainer),
                  ),
                  title: const Text('Auto-detect Location'),
                  subtitle: const Text('Using device GPS'),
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
                    Text('Manual Entry', style: Theme.of(context).textTheme.labelMedium),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _locationController,
                      decoration: InputDecoration(
                        hintText: 'Enter city name',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: IconButton(
                          icon: const Icon(Icons.arrow_forward),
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
            _sectionLabel(context, 'PRAYER TIMES & ADHAN'),
            _groupCard(context, children: [
              Consumer<PrayerTimesProvider>(
                builder: (context, provider, _) => ListTile(
                  title: const Text('Calculation Method'),
                  subtitle: Text(provider.availableCalculationMethods[provider.calculationMethod] ?? ''),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _showCalculationMethodPicker(context, provider),
                ),
              ),
              const Divider(height: 1),
              Consumer<PrayerTimesProvider>(
                builder: (context, provider, _) => ListTile(
                  title: const Text('Time Offsets'),
                  subtitle: const Text('Adjust individual prayer times'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _showTimeOffsetsSheet(context, provider),
                ),
              ),
              const Divider(height: 1),
              SwitchListTile(
                title: const Text('Show Imsak Time'),
                subtitle: const Text('Display Imsak time on the main screen'),
                value: _showImsak,
                onChanged: _toggleImsak,
              ),
              const Divider(height: 1),
              Consumer<PrayerTimesProvider>(
                builder: (context, provider, _) => SwitchListTile(
                  title: const Text('Adhan Notifications'),
                  subtitle: const Text('Play Adhan and show notifications at prayer times'),
                  value: provider.notificationsEnabled,
                  onChanged: (v) => provider.setNotificationsEnabled(v),
                ),
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Text('Individual Adhan Settings', style: Theme.of(context).textTheme.labelMedium),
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
    final currentFile = provider.getAdhanFile(prayer) ?? _adhanFiles.first;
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
          SizedBox(width: 64, child: Text(prayer, style: const TextStyle(fontWeight: FontWeight.w600))),
          Expanded(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: currentFile,
                isExpanded: true,
                items: _adhanFiles
                    .map((f) => DropdownMenuItem(
                          value: f,
                          child: Text(f.replaceAll('adhan_', '').replaceAll('.mp3', ''), overflow: TextOverflow.ellipsis),
                        ))
                    .toList(),
                onChanged: enabled ? (v) { if (v != null) provider.setAdhanFile(prayer, v); } : null,
              ),
            ),
          ),
          IconButton(
            icon: Icon(enabled ? Icons.volume_up_outlined : Icons.volume_off_outlined),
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
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Text('Calculation Method', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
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
              const Text('Time Offsets (minutes)', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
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
            child: Text(prayer, style: TextStyle(fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.primary)),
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
