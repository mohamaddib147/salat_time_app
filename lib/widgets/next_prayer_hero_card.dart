import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../prayer_times_provider.dart';
import 'brand_marks.dart';

const Map<String, String> _prayerSubtitle = {
  'Fajr': 'Dawn',
  'Dhuhr': 'Midday',
  'Asr': 'Afternoon',
  'Maghrib': 'Sunset',
  'Isha': 'Nightfall',
};

/// The hero "next prayer" countdown card - the app's single most useful
/// piece of information, previously only visible on the Android home-screen
/// widget. Ticks its own countdown every second independent of the
/// provider's timer (which only fires on prayer changes).
class NextPrayerHeroCard extends StatefulWidget {
  const NextPrayerHeroCard({super.key});

  @override
  State<NextPrayerHeroCard> createState() => _NextPrayerHeroCardState();
}

class _NextPrayerHeroCardState extends State<NextPrayerHeroCard> {
  Timer? _ticker;
  Duration _remaining = Duration.zero;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    WidgetsBinding.instance.addPostFrameCallback((_) => _tick());
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _tick() {
    if (!mounted) return;
    final target = context.read<PrayerTimesProvider>().nextPrayerDateTime;
    setState(() {
      _remaining = target == null ? Duration.zero : target.difference(DateTime.now());
    });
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
    final provider = context.watch<PrayerTimesProvider>();
    final name = provider.nextPrayerName;
    final subtitle = _prayerSubtitle[name] ?? '';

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
          Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                'NEXT PRAYER',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colorScheme.onPrimaryContainer,
                  letterSpacing: 2,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                name ?? '—',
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
                _format(_remaining),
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
}
