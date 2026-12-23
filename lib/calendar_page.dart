import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:intl/intl.dart';
import 'prayer_times_provider.dart';
import 'l10n.dart';
import 'widgets/app_background.dart';

class DayPrayerTimes {
  final DateTime gregorianDate;
  final HijriCalendar hijriDate;
  final Map<String, DateTime>? prayerTimes;

  DayPrayerTimes({
    required this.gregorianDate,
    required this.hijriDate,
    this.prayerTimes,
  });
}

class CalendarPage extends StatefulWidget {
  const CalendarPage({super.key});

  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage>
    with SingleTickerProviderStateMixin {
  late HijriCalendar _selectedHijriDate;
  late DateTime _selectedGregorianDate;

  // Hijri month names
  final List<String> _hijriMonths = [
    'Muharram',
    'Safar',
    'Rabi\' al-Awwal',
    'Rabi\' al-Thani',
    'Jumada al-Ula',
    'Jumada al-Thani',
    'Rajab',
    'Sha\'ban',
    'Ramadan',
    'Shawwal',
    'Dhu al-Qi\'dah',
    'Dhu al-Hijjah',
  ];

  static const _hijriMonthsArabic = [
    'محرم', 'صفر', 'ربيع الأول', 'ربيع الآخر', 'جمادى الأولى', 'جمادى الآخرة',
    'رجب', 'شعبان', 'رمضان', 'شوال', 'ذو القعدة', 'ذو الحجة',
  ];

  String getHijriMonthName(int month) {
    if (month < 1 || month > 12) return '';
    if (context.isArabic) return _hijriMonthsArabic[month - 1];
    return _hijriMonths[month - 1];
  }

  late AnimationController _animationController;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: 300),
    );

    _selectedHijriDate = HijriCalendar.now();
    _selectedGregorianDate = DateTime.now();

    // Start the initial animation
    _animationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Prayer Calendar', 'تقويم الصلاة'))),
      body: AppBackground(
        child: Column(
          children: [
            _buildCalendarHeader(),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: _buildMonthlyTable(),
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  Future<void> _goToPreviousMonth() async {
    // Start reverse animation
    await _animationController.reverse();

    // Update Hijri date
    _selectedHijriDate =
        HijriCalendar()
          ..hYear =
              _selectedHijriDate.hMonth == 1
                  ? _selectedHijriDate.hYear - 1
                  : _selectedHijriDate.hYear
          ..hMonth =
              _selectedHijriDate.hMonth == 1
                  ? 12
                  : _selectedHijriDate.hMonth - 1
          ..hDay = 1;

    // Convert Hijri to Gregorian for synchronization
    DateTime newGregorianDate = _selectedHijriDate.hijriToGregorian(
      _selectedHijriDate.hYear,
      _selectedHijriDate.hMonth,
      1,
    );

    // Update Gregorian dates
    _selectedGregorianDate = newGregorianDate;

    // Forward animation for new content
    await _animationController.forward();
  }

  Future<void> _goToNextMonth() async {
    // Start reverse animation
    await _animationController.reverse();

    // Update Hijri date
    _selectedHijriDate =
        HijriCalendar()
          ..hYear =
              _selectedHijriDate.hMonth == 12
                  ? _selectedHijriDate.hYear + 1
                  : _selectedHijriDate.hYear
          ..hMonth =
              _selectedHijriDate.hMonth == 12
                  ? 1
                  : _selectedHijriDate.hMonth + 1
          ..hDay = 1;

    // Convert Hijri to Gregorian for synchronization
    DateTime newGregorianDate = _selectedHijriDate.hijriToGregorian(
      _selectedHijriDate.hYear,
      _selectedHijriDate.hMonth,
      1,
    );

    // Update Gregorian dates
    _selectedGregorianDate = newGregorianDate;

    // Forward animation for new content
    await _animationController.forward();
  }

  Future<void> _showMonthYearPicker() async {
    final result = await showDialog<Map<String, int>>(
      context: context,
      builder: (BuildContext context) {
        int selectedYear = _selectedHijriDate.hYear;
        int selectedMonth = _selectedHijriDate.hMonth;

        final theme = Theme.of(context);
        // The dialog is its own route, so it needs its own setState.
        return StatefulBuilder(builder: (context, setState) => AlertDialog(
          title: Text(context.tr('Select Month & Year', 'اختر الشهر والسنة')),
          content: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Year selector
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      icon: Icon(Icons.remove_circle_outline),
                      onPressed: () {
                        setState(() => selectedYear--);
                      },
                    ),
                    Text(
                      selectedYear.toString(),
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.add_circle_outline),
                      onPressed: () {
                        setState(() => selectedYear++);
                      },
                    ),
                  ],
                ),
                SizedBox(height: 20),
                // Month grid
                GridView.count(
                  shrinkWrap: true,
                  crossAxisCount: 3,
                  children: List.generate(12, (index) {
                    final month = index + 1;
                    final isSelected = month == selectedMonth;
                    return InkWell(
                      onTap: () {
                        setState(() => selectedMonth = month);
                      },
                      child: Container(
                        margin: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color:
                              isSelected
                                  ? theme.colorScheme.primary.withValues(
                                    alpha: 0.2,
                                  )
                                  : null,
                          border: Border.all(
                            color:
                                isSelected
                                    ? theme.colorScheme.primary
                                    : Colors.transparent,
                          ),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Center(
                          child: Text(
                            getHijriMonthName(month),
                            style: TextStyle(
                              fontWeight:
                                  isSelected
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              child: Text(
                context.tr('Cancel', 'إلغاء'),
                style: TextStyle(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
              onPressed: () => Navigator.of(context).pop(),
            ),
            TextButton(
              child: Text(
                context.tr('OK', 'موافق'),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              onPressed: () {
                Navigator.of(
                  context,
                ).pop({'year': selectedYear, 'month': selectedMonth});
              },
            ),
          ],
        ));
      },
    );

    if (result != null) {
      await _animationController.reverse();

      _selectedHijriDate =
          HijriCalendar()
            ..hYear = result['year']!
            ..hMonth = result['month']!
            ..hDay = 1;

      _selectedGregorianDate = _selectedHijriDate.hijriToGregorian(
        _selectedHijriDate.hYear,
        _selectedHijriDate.hMonth,
        1,
      );

      if (mounted) setState(() {});

      await _animationController.forward();
    }
  }

  Widget _buildCalendarHeader() {
    final theme = Theme.of(context);
    final mutedColor = theme.colorScheme.onSurface.withValues(alpha: 0.6);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _circleNavButton(Icons.chevron_left, () async {
              await _goToPreviousMonth();
              if (mounted) setState(() {});
            }),
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: _showMonthYearPicker,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                  children: [
                    Text(
                      '${getHijriMonthName(_selectedHijriDate.hMonth)} ${_selectedHijriDate.hYear}',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      DateFormat(
                        'MMMM yyyy',
                      ).format(_selectedGregorianDate).toUpperCase(),
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: mutedColor,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            _circleNavButton(Icons.chevron_right, () async {
              await _goToNextMonth();
              if (mounted) setState(() {});
            }),
          ],
        ),
      ),
    );
  }

  Widget _circleNavButton(IconData icon, VoidCallback onPressed) {
    final theme = Theme.of(context);
    return CircleAvatar(
      backgroundColor: theme.colorScheme.surfaceContainerLowest,
      child: IconButton(icon: Icon(icon), onPressed: onPressed),
    );
  }

  // Removed unused day header builder from previous grid view implementation

  Widget _buildMonthlyTable() {
    return Consumer<PrayerTimesProvider>(
      builder: (context, provider, child) {
        final h = _selectedHijriDate;
        final first = h.hijriToGregorian(h.hYear, h.hMonth, 1);
        final rows = <DayPrayerTimes>[];
        for (int i = 0; i < 30; i++) {
          final d = DateTime(first.year, first.month, first.day + i);
          final hijri = HijriCalendar.fromDate(d);
          if (hijri.hMonth != h.hMonth) break;
          rows.add(
            DayPrayerTimes(
              gregorianDate: d,
              hijriDate: hijri,
              prayerTimes: provider.getPrayerTimesForDate(d),
            ),
          );
        }
        final theme = Theme.of(context);
        final arabic = context.isArabic;
        final headerStyle = theme.textTheme.labelMedium?.copyWith(
          color: theme.colorScheme.onPrimaryContainer,
          fontWeight: FontWeight.w700,
        );
        Text cell(String text, {TextStyle? style}) => Text(
          text,
          overflow: TextOverflow.ellipsis,
          maxLines: 1,
          style: style,
        );

        final today = DateTime.now();
        bool isToday(DateTime d) =>
            d.year == today.year &&
            d.month == today.month &&
            d.day == today.day;

        final tableRows = <TableRow>[
          TableRow(
            decoration: BoxDecoration(
              color: theme.colorScheme.primaryContainer,
            ),
            children: [
              for (final h in [
                context.tr('Date', 'التاريخ'),
                context.tr('Day', 'اليوم'),
                context.tr('Hijri', 'هجري'),
                prayerLabel('Fajr', arabic: arabic),
                context.tr('Shurouq', 'الشروق'),
                prayerLabel('Dhuhr', arabic: arabic),
                prayerLabel('Asr', arabic: arabic),
                prayerLabel('Maghrib', arabic: arabic),
                prayerLabel('Isha', arabic: arabic),
              ])
                Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: cell(h, style: headerStyle),
                ),
            ],
          ),
          ...rows.map((e) {
            final d = e.gregorianDate;
            final h = e.hijriDate;
            final t = e.prayerTimes;
            final highlight = isToday(d);
            String fmt(DateTime? instant) =>
                instant == null ? '-' : provider.formatTime(instant);
            final rowStyle =
                highlight
                    ? TextStyle(
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.onSecondaryContainer,
                    )
                    : null;
            return TableRow(
              decoration:
                  highlight
                      ? BoxDecoration(
                        color: theme.colorScheme.secondaryContainer.withValues(
                          alpha: 0.4,
                        ),
                      )
                      : null,
              children: [
                Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: cell(DateFormat('d').format(d), style: rowStyle),
                ),
                Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: cell(DateFormat('EEE').format(d), style: rowStyle),
                ),
                Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: cell(
                    '${h.hDay} ${getHijriMonthName(h.hMonth)}',
                    style: rowStyle,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: cell(fmt(t?['Fajr']), style: rowStyle),
                ),
                Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: cell(fmt(t?['Sunrise']), style: rowStyle),
                ),
                Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: cell(fmt(t?['Dhuhr']), style: rowStyle),
                ),
                Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: cell(fmt(t?['Asr']), style: rowStyle),
                ),
                Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: cell(fmt(t?['Maghrib']), style: rowStyle),
                ),
                Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: cell(fmt(t?['Isha']), style: rowStyle),
                ),
              ],
            );
          }),
        ];

        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: MediaQuery.of(context).size.width,
            ),
            child: SingleChildScrollView(
              child: Table(
                border: TableBorder.all(
                  color: theme.colorScheme.outline.withValues(alpha: 0.3),
                  width: 1,
                ),
                defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                columnWidths: const {
                  0: FixedColumnWidth(56), // Date
                  1: FixedColumnWidth(56), // Day
                  2: FixedColumnWidth(140), // Hijri
                  3: FixedColumnWidth(80),
                  4: FixedColumnWidth(80),
                  5: FixedColumnWidth(80),
                  6: FixedColumnWidth(80),
                  7: FixedColumnWidth(80),
                  8: FixedColumnWidth(80),
                },
                children: tableRows,
              ),
            ),
          ),
        );
      },
    );
  }
}
