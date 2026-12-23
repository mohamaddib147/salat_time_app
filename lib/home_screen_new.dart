import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:easy_date_timeline/easy_date_timeline.dart';
import 'prayer_times_provider.dart';
import 'l10n.dart';
import 'calendar_page.dart';
import 'settings_screen.dart';
import 'tasbih_screen.dart';
import 'qibla_screen.dart';
import 'quran/surah_list_screen.dart';
import 'quran/bookmarks_screen.dart';
import 'quran/search_screen.dart';
import 'services/audio_service.dart';
import 'services/permission_service.dart';
import 'services/prayer_calculator.dart';
import 'services/prayer_schedule.dart';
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
  int? _suggestedMethod;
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
    if (!mounted) return;
    final provider = Provider.of<PrayerTimesProvider>(context, listen: false);
    // Not awaited with the location: that also waits for alarm scheduling.
    PermissionService.country().then((country) {
      if (mounted) setState(() => _suggestedMethod = suggestedMethod(country));
    });
    await provider.initializeLocation();
  }

  void _openSearch() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const SearchScreen()),
    );
  }

  void _openCalendar() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const CalendarPage()),
    );
  }

  void _openSaved() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const BookmarksScreen()),
    );
  }

  void _openSettings() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const SettingsScreen()),
    );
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
              if (_tab == 0)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 20),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      ScreenTitle(context.tr('Prayer', 'الصلاة')),
                      Flexible(
                        child: Wrap(
                          alignment: WrapAlignment.end,
                          spacing: 4,
                          children: [
                            TextButton.icon(
                              onPressed:
                                  () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => const TasbihScreen(),
                                    ),
                                  ),
                              icon: const Icon(Icons.adjust),
                              label: Text(context.tr('Tasbih', 'التسبيح')),
                            ),
                            TextButton.icon(
                              onPressed:
                                  () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => const QiblaScreen(),
                                    ),
                                  ),
                              icon: const Icon(Icons.explore_outlined),
                              label: Text(context.tr('Qibla', 'القبلة')),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                )
              else
                ScreenTitle(context.tr('Surah List', 'السور')),
              Expanded(
                child: _tab == 0 ? _buildPrayerTab() : const SurahListBody(),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _tab,
        onTap: _onNavTap,
        type: BottomNavigationBarType.fixed,
        items: [
          BottomNavigationBarItem(
            icon: const Icon(Icons.access_time),
            label: context.tr('Prayer', 'الصلاة'),
          ),
          BottomNavigationBarItem(
            icon: const Icon(Icons.menu_book),
            label: context.tr('Quran', 'القرآن'),
          ),
          BottomNavigationBarItem(
            icon: const Icon(Icons.calendar_today),
            label: context.tr('Calendar', 'التقويم'),
          ),
          BottomNavigationBarItem(
            icon: const Icon(Icons.bookmark),
            label: context.tr('Saved', 'المحفوظات'),
          ),
          BottomNavigationBarItem(
            icon: const Icon(Icons.settings),
            label: context.tr('Settings', 'الإعدادات'),
          ),
        ],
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
            key: ValueKey(context.isArabic),
            locale: context.isArabic ? 'ar' : 'en_US',
            initialDate: _selectedDate,
            onDateChange: (date) {
              setState(() {
                _selectedDate = date;
                _hijriDate = HijriCalendar.fromDate(date);
              });
            },
          ),
        ),
        Expanded(child: _buildPrayerTimesList()),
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
                DateUtils.isSameDay(now, DateTime.now())
                    ? context.tr('Today', 'اليوم')
                    : DateFormat('EEEE').format(now),
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          Text(
            '${_hijriDate.toFormat("dd MMMM yyyy")} ${context.tr('AH', 'هـ')}',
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
        final theme = Theme.of(context);
        final data = provider.getPrayerTimesForDate(_selectedDate);
        if (data == null) {
          if (provider.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  provider.errorMessage ??
                      context.tr(
                        'Choose a location to see prayer times.',
                        'اختر موقعاً لعرض أوقات الصلاة.',
                      ),
                ),
                TextButton(
                  onPressed: provider.fetchTimesByGps,
                  child: Text(context.tr('Retry GPS', 'إعادة المحاولة')),
                ),
              ],
            ),
          );
        }
        final now = DateTime.now();
        final entryList =
            data.entries
                .where(
                  (e) =>
                      dailyPrayers.contains(e.key) ||
                      (e.key == 'Imsak' && provider.showImsak),
                )
                .toList();
        final started =
            entryList
                .where((e) => e.key != 'Imsak' && !e.value.isAfter(now))
                .toList()
              ..sort((a, b) => a.value.compareTo(b.value));
        final current =
            DateUtils.isSameDay(now, _selectedDate)
                ? started.lastOrNull?.key
                : null;
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          children: [
            if (DateUtils.isSameDay(now, _selectedDate))
              const NextPrayerHeroCard(),
            if (!provider.methodChosen) _methodPrompt(context, provider),
            const SizedBox(height: 20),
            ...List.generate(entryList.length, (index) {
              final entry = entryList[index];
              final isCurrentPrayer = entry.key == current;
              final gold = theme.colorScheme.secondaryContainer;
              final onSurfaceMuted = theme.colorScheme.onSurface.withValues(
                alpha: 0.6,
              );
              final adhanOn = provider.getAdhanEnabled(entry.key);

              final card = Card(
                elevation: isCurrentPrayer ? 3 : 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side:
                      isCurrentPrayer
                          ? BorderSide(color: gold, width: 1.5)
                          : BorderSide(
                            color: theme.colorScheme.outlineVariant.withValues(
                              alpha: 0.3,
                            ),
                            width: 0.5,
                          ),
                ),
                color:
                    isCurrentPrayer
                        ? theme.colorScheme.surfaceContainerLowest
                        : null,
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor:
                        isCurrentPrayer
                            ? gold.withValues(alpha: 0.35)
                            : theme.colorScheme.surfaceContainerHigh,
                    child: Icon(
                      _getPrayerIcon(entry.key),
                      color:
                          isCurrentPrayer
                              ? theme.colorScheme.onSecondaryContainer
                              : onSurfaceMuted,
                    ),
                  ),
                  title: Text(
                    prayerLabel(entry.key, arabic: context.isArabic),
                    style: TextStyle(
                      fontWeight:
                          isCurrentPrayer ? FontWeight.bold : FontWeight.normal,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                  subtitle: Text(provider.formatTime(entry.value)),
                  trailing: entry.key == 'Imsak' ? null : ValueListenableBuilder<bool>(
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
                                tooltip:
                                    isThisPlaying
                                        ? context.tr('Stop Adhan', 'إيقاف الأذان')
                                        : context.tr('Play Adhan', 'تشغيل الأذان'),
                                icon: Icon(
                                  isThisPlaying
                                      ? Icons.stop_rounded
                                      : Icons.play_arrow_rounded,
                                  color: theme.colorScheme.onSecondaryContainer,
                                ),
                                onPressed: () async {
                                  await AudioService().togglePlayFor(entry.key);
                                },
                              ),
                            );
                          }
                          return IconButton(
                            tooltip:
                                adhanOn
                                    ? context.tr('Adhan on', 'الأذان مفعل')
                                    : context.tr('Adhan muted', 'الأذان مكتوم'),
                            icon: Icon(
                              adhanOn
                                  ? Icons.notifications_active_outlined
                                  : Icons.notifications_off_outlined,
                            ),
                            color: onSurfaceMuted,
                            onPressed:
                                () => provider.setAdhanEnabled(
                                  entry.key,
                                  !adhanOn,
                                ),
                          );
                        },
                      );
                    },
                  ),
                ),
              );

              final animated = FadeSlideIn(
                delay: Duration(milliseconds: 60 * index),
                child:
                    isCurrentPrayer
                        ? PulsingGlow(
                          color: theme.colorScheme.secondaryContainer,
                          child: card,
                        )
                        : card,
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
  }

  // Shown once to people who set a location before the app asked for a method.
  Widget _methodPrompt(BuildContext context, PrayerTimesProvider provider) {
    final names = provider.availableCalculationMethods;
    final suggested =
        _suggestedMethod == provider.calculationMethod
            ? null
            : _suggestedMethod;
    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.tr(
                'Check your calculation method. Prayer times use:',
                'تحقق من طريقة الحساب. أوقات الصلاة تُحسب وفق:',
              ),
            ),
            Text(
              names[provider.calculationMethod] ?? '',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            if (suggested != null) ...[
              const SizedBox(height: 8),
              Text(context.tr('Usual in your country:', 'المعتمدة في بلدك:')),
              Text(
                names[suggested] ?? '',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ],
            Wrap(
              spacing: 8,
              children: [
                if (suggested != null)
                  FilledButton(
                    onPressed: () => provider.setCalculationMethod(suggested),
                    child: Text(context.tr('Use suggested', 'استخدام المقترحة')),
                  ),
                TextButton(
                  onPressed: _openSettings,
                  child: Text(context.tr('Change', 'تغيير')),
                ),
                TextButton(
                  onPressed:
                      () => provider.setCalculationMethod(
                        provider.calculationMethod,
                      ),
                  child: Text(context.tr('Keep it', 'الإبقاء عليها')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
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
