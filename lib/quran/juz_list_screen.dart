import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:quran/quran.dart' as quran;
import 'quran_provider.dart';
import 'quran_reader_screen.dart';
import '../l10n.dart';

/// Embedded Juz list content (no own Scaffold/AppBar) - shown inside the
/// Quran tab's Surah/Juz segmented toggle.
class JuzListBody extends StatelessWidget {
  const JuzListBody({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<QuranProvider>();
    final items = List<int>.generate(quran.totalJuzCount, (i) => i + 1);
    final currentJuz = provider.service.getJuzForPage(provider.currentPage);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      itemCount: items.length + 1,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, i) {
        if (i == 0) {
          final startRef = provider.service.getJuzStartRef(currentJuz);
          final range = provider.service.getJuzPageRange(currentJuz);
          final endSurah = _surahAtPage(provider, range.end);
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ChangeNotifierProvider.value(
                    value: provider,
                    child: QuranReaderScreen(startPage: range.start),
                  ),
                ),
              ),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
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
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(context.tr('CONTINUE READING', 'متابعة القراءة'),
                              style: theme.textTheme.labelMedium
                                  ?.copyWith(color: colorScheme.secondaryContainer, letterSpacing: context.isArabic ? 0 : 1.5)),
                          const SizedBox(height: 4),
                          Text(context.tr('Juz $currentJuz', 'الجزء $currentJuz'),
                              style: theme.textTheme.titleLarge
                                  ?.copyWith(color: colorScheme.onPrimary, fontWeight: FontWeight.w700)),
                          Text(
                            context.tr(
                              '${quran.getSurahName(startRef.surah)} (Ayah ${startRef.ayah}) - ${quran.getSurahName(endSurah)}',
                              '${quran.getSurahNameArabic(startRef.surah)} (آية ${startRef.ayah}) - ${quran.getSurahNameArabic(endSurah)}',
                            ),
                            style: theme.textTheme.bodySmall?.copyWith(color: colorScheme.onPrimary.withValues(alpha: 0.7)),
                          ),
                        ],
                      ),
                    ),
                    CircleAvatar(
                      backgroundColor: colorScheme.secondaryContainer,
                      child: Icon(Icons.play_arrow, color: colorScheme.onSecondaryContainer),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        final juz = items[i - 1];
        final startPage = provider.service.getFirstPageOfJuz(juz);
        final endPage = provider.service.getLastPageOfJuz(juz);
        final startRef = provider.service.getJuzStartRef(juz);
        final endSurah = _surahAtPage(provider, endPage);
        return Card(
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: theme.colorScheme.surfaceContainerHigh,
              child: Text('$juz', style: theme.textTheme.labelLarge),
            ),
            title: Text(context.tr(
              '${quran.getSurahName(startRef.surah)} ${startRef.ayah}',
              '${quran.getSurahNameArabic(startRef.surah)} ${startRef.ayah}',
            )),
            subtitle: Text(context.tr(
              '${quran.getSurahName(endSurah)} • Pg $startPage-$endPage',
              '${quran.getSurahNameArabic(endSurah)} • ص $startPage-$endPage',
            )),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ChangeNotifierProvider.value(
                    value: provider,
                    child: QuranReaderScreen(startPage: startPage),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  int _surahAtPage(QuranProvider provider, int page) {
    return provider.service.getPageSurahInfo(page)['index'] as int;
  }
}
