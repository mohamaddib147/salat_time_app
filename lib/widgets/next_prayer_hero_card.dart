import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../prayer_times_provider.dart';
import '../services/ramadan_mode.dart';
import '../l10n.dart';
import 'brand_marks.dart';

const Map<String, (String, String)> _prayerSubtitle = {
  'Fajr': ('Dawn', 'الصبح'),
  'Dhuhr': ('Midday', 'منتصف النهار'),
  'Asr': ('Afternoon', 'بعد الظهيرة'),
  'Maghrib': ('Sunset', 'الغروب'),
  'Isha': ('Nightfall', 'الليل'),
};

/// The hero "next prayer" countdown card - the app's single most useful
/// piece of information, previously only visible on the Android home-screen
/// widget. Ticks its own countdown every second independent of the
/// provider's timer (which only fires on prayer changes).
class NextPrayerHeroCard extends StatefulWidget {
  const NextPrayerHeroCard({super.key, this.now = DateTime.now});

  final DateTime Function() now;

  @override
  State<NextPrayerHeroCard> createState() => _NextPrayerHeroCardState();
}

class _NextPrayerHeroCardState extends State<NextPrayerHeroCard> {
  Timer? _ticker;
  late DateTime _now;
  int? _ramadanDay;
  List<Map<String, DateTime>>? _ramadanTimes;

  @override
  void initState() {
    super.initState();
    _now = widget.now();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      final now = widget.now();
      if (!DateUtils.isSameDay(now, _now)) {
        _now = now;
        _loadRamadanTimes(context.read<PrayerTimesProvider>());
      }
      setState(() => _now = now);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _loadRamadanTimes(context.watch<PrayerTimesProvider>());
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _loadRamadanTimes(PrayerTimesProvider provider) {
    _ramadanDay = ramadanDay(_now);
    final mode = provider.ramadanMode;
    _ramadanTimes = null;
    if (!mode.isActive(_ramadanDay)) return;
    final schedule = <Map<String, DateTime>>[];
    for (final offset in [-1, 0, 1]) {
      final date = DateTime.utc(_now.year, _now.month, _now.day + offset);
      if (!mode.isActive(ramadanDay(date))) continue;
      final times = provider.getPrayerTimesForDate(date);
      if (times != null) schedule.add(times);
    }
    _ramadanTimes = schedule;
  }

  String _format(Duration d) {
    if (d.isNegative) return '00:00:00';
    final h = d.inHours.toString().padLeft(2, '0');
    final m = (d.inMinutes % 60).toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final provider = context.read<PrayerTimesProvider>();
    final name = provider.nextPrayerName;
    final words = _prayerSubtitle[name];
    final subtitle = words == null ? '' : context.tr(words.$1, words.$2);
    final remaining = provider.nextPrayerDateTime?.difference(_now);
    final ramadanTimes = _ramadanTimes;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(24, 22, 24, 22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            colorScheme.primaryContainer,
            Color.lerp(colorScheme.primaryContainer, Colors.black, 0.25)!,
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: colorScheme.primaryContainer.withValues(alpha: 0.35),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -6,
            bottom: -6,
            child: Opacity(
              opacity: 0.1,
              child: MosqueSilhouette(size: 96, color: colorScheme.onPrimary),
            ),
          ),
          if (ramadanTimes != null)
            _buildRamadanCountdowns(context, ramadanTimes)
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  context.tr('NEXT PRAYER', 'الصلاة القادمة'),
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colorScheme.onPrimaryContainer,
                    // Letter spacing breaks Arabic joining.
                    letterSpacing: context.isArabic ? 0 : 2,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  name == null
                      ? '—'
                      : prayerLabel(name, arabic: context.isArabic),
                  style: theme.textTheme.headlineLarge?.copyWith(
                    color: colorScheme.onPrimary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onPrimary.withValues(alpha: 0.7),
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                Text(
                  _format(remaining ?? Duration.zero),
                  style: theme.textTheme.displaySmall?.copyWith(
                    color: colorScheme.onPrimary,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildRamadanCountdowns(
    BuildContext context,
    List<Map<String, DateTime>> times,
  ) {
    final theme = Theme.of(context);
    final ink = theme.colorScheme.onPrimaryContainer;
    final targets = ramadanCountdownTargets(_now, times);
    final day = _ramadanDay;

    Widget countdown(String label, DateTime? target) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          target != null && !DateUtils.isSameDay(target.toLocal(), _now)
              ? '$label · ${context.tr('Tomorrow', 'غداً')}'
              : label,
          textAlign: TextAlign.center,
          style: TextStyle(color: ink),
        ),
        Text(
          target == null ? '—' : _format(target.difference(_now)),
          textAlign: TextAlign.center,
          style: theme.textTheme.titleLarge?.copyWith(
            color: ink,
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          day == null
              ? context.tr('Ramadan mode', 'وضع رمضان')
              : context.tr('Day $day of Ramadan', 'اليوم $day من رمضان'),
          textAlign: TextAlign.center,
          style: theme.textTheme.titleMedium?.copyWith(
            color: ink,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 16),
        if (targets.suhoorEnds == null &&
            targets.iftar == null &&
            times.isNotEmpty)
          Text(
            context.tr('Ramadan countdowns complete', 'انتهى العد التنازلي لرمضان'),
            textAlign: TextAlign.center,
            style: TextStyle(color: ink),
          )
        else
          Wrap(
            alignment: WrapAlignment.spaceEvenly,
            spacing: 16,
            runSpacing: 12,
            children: [
              if (targets.suhoorEnds != null || times.isEmpty)
                countdown(
                  context.tr('Suhoor ends (Fajr)', 'ينتهي السحور (الفجر)'),
                  targets.suhoorEnds,
                ),
              if (targets.iftar != null || times.isEmpty)
                countdown(
                  context.tr('Iftar (Maghrib)', 'الإفطار (المغرب)'),
                  targets.iftar,
                ),
            ],
          ),
      ],
    );
  }
}
