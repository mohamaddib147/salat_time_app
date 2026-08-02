import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:easy_date_timeline/easy_date_timeline.dart';
import 'prayer_times_provider.dart';
import 'calendar_page.dart';
import 'settings_screen.dart';
import 'quran/surah_list_screen.dart';
import 'quran/bookmarks_screen.dart';
import 'quran/search_screen.dart';
import 'services/audio_service.dart';
import 'services/permission_service.dart';
import 'services/prayer_time_scheduler.dart';
import 'services/widget_data_service.dart';
import 'widgets/app_background.dart';
import 'widgets/app_shell_header.dart';
import 'widgets/fade_slide_in.dart';
import 'widgets/next_prayer_hero_card.dart';
import 'widgets/pulsing_glow.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;
  late HijriCalendar _hijriDate;
  DateTime _selectedDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    _hijriDate = HijriCalendar.now();
    // Defer until after the first frame: fetchTimesByGps() calls notifyListeners()
    // synchronously before its first await, which would otherwise fire while this
    // widget is still being built ("setState() or markNeedsBuild() called during build").
    WidgetsBinding.instance.addPostFrameCallback((_) => _initPrayerTimes());
  }

  void _initPrayerTimes() async {
    final provider = Provider.of<PrayerTimesProvider>(context, listen: false);
    await provider.fetchTimesByGps();
  }

  Future<void> _checkPermissions() async {
    final permissions = await PermissionService().checkAllPermissions();
    final hasNotification = permissions['notification'] ?? false;

    String status = hasNotification ? 'All permissions granted ✓' : 'Missing permissions ❌';
    String details = 'Notifications: ${hasNotification ? 'Granted' : 'Denied'}';

    if (!mounted) return;
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Permission Status'),
        content: Text('$status\n\n$details'),
        actions: [
          if (!hasNotification)
            TextButton(
              child: const Text('Request Permissions'),
              onPressed: () {
                Navigator.of(context).pop();
                PermissionService().requestAllPermissions(context);
              },
            ),
          TextButton(
            child: const Text('OK'),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }

  void _openSearch() {
    Navigator.push(context, MaterialPageRoute(builder: (_) => const SearchScreen()));
  }

  void _openCalendar() {
    Navigator.push(context, MaterialPageRoute(builder: (_) => const CalendarPage()));
  }

  void _openSaved() {
    Navigator.push(context, MaterialPageRoute(builder: (_) => const BookmarksScreen()));
  }

  void _openSettings() {
    Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen()));
  }

  void _onNavTap(int i) {
    switch (i) {
      case 0:
      case 1:
        setState(() => _tab = i);
        break;
      case 2:
        _openCalendar();
        break;
      case 3:
        _openSaved();
        break;
      case 4:
        _openSettings();
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AppBackground(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              AppShellHeader(
                onSearchTap: _openSearch,
                onProfileTap: _openSettings,
              ),
              ScreenTitle(_tab == 0 ? 'Prayer' : 'Surah List'),
              Expanded(
                child: _tab == 0 ? _buildPrayerTab() : const SurahListBody(),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: _tab == 0
          ? FloatingActionButton.small(
              heroTag: 'permissions',
              tooltip: 'Prayer options',
              onPressed: () => _showPrayerMenu(context),
              child: const Icon(Icons.more_horiz),
            )
          : null,
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _tab,
        onTap: _onNavTap,
        type: BottomNavigationBarType.fixed,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.access_time), label: 'Prayer'),
          BottomNavigationBarItem(icon: Icon(Icons.menu_book), label: 'Quran'),
          BottomNavigationBarItem(icon: Icon(Icons.calendar_today), label: 'Calendar'),
          BottomNavigationBarItem(icon: Icon(Icons.bookmark), label: 'Saved'),
          BottomNavigationBarItem(icon: Icon(Icons.settings), label: 'Settings'),
        ],
      ),
    );
  }

  void _showPrayerMenu(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.verified_user_outlined),
              title: const Text('Check Permissions'),
              onTap: () {
                Navigator.pop(sheetContext);
                _checkPermissions();
              },
            ),
            ListTile(
              leading: const Icon(Icons.notifications_active_outlined),
              title: const Text('Test Adhan (1 min)'),
              onTap: () async {
                Navigator.pop(sheetContext);
                final ok = await PermissionService().requestAllPermissions(context);
                if (!ok) return;
                if (!context.mounted) return;
                final provider = Provider.of<PrayerTimesProvider>(context, listen: false);
                final next = provider.nextPrayerName ?? 'Asr';
                await PrayerTimeScheduler.scheduleTestAlarm(delay: const Duration(minutes: 1), prayerName: next);
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Scheduled test Adhan for $next in 1 minute')),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.widgets_outlined),
              title: const Text('Update Home Widget'),
              onTap: () async {
                Navigator.pop(sheetContext);
                final provider = Provider.of<PrayerTimesProvider>(context, listen: false);
                try {
                  await WidgetDataService.updateNextPrayerData(provider);
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Widget updated successfully')),
                  );
                } catch (_) {
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Failed to update widget')),
                  );
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPrayerTab() {
    return Column(
      children: [
        _buildDateHeader(),
        // Date selector timeline
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8.0),
          child: EasyDateTimeLine(
            initialDate: _selectedDate,
            onDateChange: (date) {
              setState(() {
                _selectedDate = date;
                _hijriDate = HijriCalendar.fromDate(date);
              });
            },
          ),
        ),
        Expanded(
          child: _buildPrayerTimesList(),
        ),
      ],
    );
  }

  Widget _buildDateHeader() {
    final now = _selectedDate;
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                DateFormat('MMM d, yyyy').format(now),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
              Text(
                'Today',
                style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
            ],
          ),
          Text(
            '${_hijriDate.toFormat("dd MMMM yyyy")} AH',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.secondary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPrayerTimesList() {
    return Consumer<PrayerTimesProvider>(
      builder: (context, provider, child) {
        return FutureBuilder<Map<String, dynamic>?>(
          future: provider.getPrayerTimesForDate(_selectedDate),
          builder: (context, snapshot) {
            final theme = Theme.of(context);
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            if (snapshot.hasError) {
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.error_outline, color: theme.colorScheme.error, size: 48),
                    const SizedBox(height: 16),
                    Text(
                      'Failed to load prayer times',
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                  ],
                ),
              );
            }

            final data = snapshot.data;
            if (data == null) {
              return const Center(child: Text('No prayer times available'));
            }

            // Only 5 daily prayers in order
            final ordered = ['Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'];
            final filtered = <String, String>{
              for (final k in ordered)
                if (data.containsKey(k)) k: data[k].toString(),
            };
            final entryList = filtered.entries.toList();

            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              children: [
                const NextPrayerHeroCard(),
                const SizedBox(height: 20),
                ...List.generate(entryList.length, (index) {
                  final entry = entryList[index];
                  final isCurrentPrayer = _isCurrentPrayer(entry.key, entry.value, filtered, provider);
                  final gold = theme.colorScheme.secondaryContainer;
                  final onSurfaceMuted = theme.colorScheme.onSurface.withValues(alpha: 0.6);
                  final adhanOn = provider.getAdhanEnabled(entry.key);

                  final card = Card(
                    elevation: isCurrentPrayer ? 3 : 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: isCurrentPrayer
                          ? BorderSide(color: gold, width: 1.5)
                          : BorderSide(color: theme.colorScheme.outlineVariant.withValues(alpha: 0.3), width: 0.5),
                    ),
                    color: isCurrentPrayer ? theme.colorScheme.surfaceContainerLowest : null,
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: isCurrentPrayer ? gold.withValues(alpha: 0.35) : theme.colorScheme.surfaceContainerHigh,
                        child: Icon(
                          _getPrayerIcon(entry.key),
                          color: isCurrentPrayer ? theme.colorScheme.onSecondaryContainer : onSurfaceMuted,
                        ),
                      ),
                      title: Text(
                        entry.key,
                        style: TextStyle(
                          fontWeight: isCurrentPrayer ? FontWeight.bold : FontWeight.normal,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                      subtitle: Text(provider.formatTime(entry.value, prayerName: entry.key)),
                      trailing: ValueListenableBuilder<bool>(
                        valueListenable: AudioService().isPlaying,
                        builder: (context, playing, _) {
                          return ValueListenableBuilder<String?>(
                            valueListenable: AudioService().currentPrayer,
                            builder: (context, current, __) {
                              final isThisPlaying = playing && current == entry.key;
                              if (isCurrentPrayer) {
                                return CircleAvatar(
                                  backgroundColor: gold,
                                  child: IconButton(
                                    tooltip: isThisPlaying ? 'Stop Adhan' : 'Play Adhan',
                                    icon: Icon(
                                      isThisPlaying ? Icons.stop_rounded : Icons.play_arrow_rounded,
                                      color: theme.colorScheme.onSecondaryContainer,
                                    ),
                                    onPressed: () async {
                                      await AudioService().togglePlayFor(entry.key);
                                    },
                                  ),
                                );
                              }
                              return IconButton(
                                tooltip: adhanOn ? 'Adhan on' : 'Adhan muted',
                                icon: Icon(adhanOn ? Icons.notifications_active_outlined : Icons.notifications_off_outlined),
                                color: onSurfaceMuted,
                                onPressed: () => provider.setAdhanEnabled(entry.key, !adhanOn),
                              );
                            },
                          );
                        },
                      ),
                    ),
                  );

                  final animated = FadeSlideIn(
                    delay: Duration(milliseconds: 60 * index),
                    child: isCurrentPrayer ? PulsingGlow(color: theme.colorScheme.secondaryContainer, child: card) : card,
                  );
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: animated,
                  );
                }),
              ],
            );
          },
        );
      },
    );
  }

  bool _isCurrentPrayer(String prayerName, String prayerTime, Map<String, String> allTimes, PrayerTimesProvider provider) {
    try {
      final now = DateFormat('HH:mm').format(DateTime.now());
      final current = _convertToMinutes(now);

      // build adjusted timeline using per-prayer offsets
      final keys = allTimes.keys.toList();
      final timesAdjusted = keys
          .map((k) => _wrapMinutes(_convertToMinutes(allTimes[k]!) + provider.getOffsetFor(k)))
          .toList();

      final adjustedThis = _wrapMinutes(_convertToMinutes(prayerTime) + provider.getOffsetFor(prayerName));
      final idx = keys.indexOf(prayerName);
      if (idx == -1) return false;

      final nextTime = idx < timesAdjusted.length - 1
          ? timesAdjusted[idx + 1]
          : _wrapMinutes(_convertToMinutes('23:59'));

      return current >= adjustedThis && current < nextTime;
    } catch (_) {
      return false;
    }
  }

  int _wrapMinutes(int m) {
    const day = 24 * 60;
    int r = m % day;
    return r < 0 ? r + day : r;
  }

  int _convertToMinutes(String time) {
    try {
      final parts = time.split(':');
      if (parts.length != 2) return 0;
      return int.parse(parts[0].trim()) * 60 + int.parse(parts[1].trim());
    } catch (_) {
      return 0;
    }
  }

  IconData _getPrayerIcon(String prayer) {
    switch (prayer.toLowerCase()) {
      case 'fajr':
        return Icons.brightness_2;
      case 'sunrise':
        return Icons.wb_sunny_outlined;
      case 'dhuhr':
        return Icons.sunny;
      case 'asr':
        return Icons.sunny_snowing;
      case 'maghrib':
        return Icons.nights_stay_outlined;
      case 'isha':
        return Icons.dark_mode;
      case 'imsak':
        return Icons.access_time;
      default:
        return Icons.access_time;
    }
  }
}
