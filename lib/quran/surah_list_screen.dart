import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:quran/quran.dart' as quran;
import 'package:url_launcher/url_launcher.dart';
import 'quran_provider.dart';
import 'quran_reader_screen.dart';
import 'juz_list_screen.dart';
import 'search_screen.dart';
import 'bookmarks_screen.dart';
import '../l10n.dart';

/// Embedded content for the Quran tab (Surah/Juz segmented view). No own
/// Scaffold/AppBar - lives under the shared shell header in [HomeScreen].
class SurahListBody extends StatefulWidget {
  const SurahListBody({super.key});

  @override
  State<SurahListBody> createState() => _SurahListBodyState();
}

class _SurahListBodyState extends State<SurahListBody> {
  bool _showJuz = false;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<QuranProvider>();
    final surahs = provider.service.getAllSurahs();
    final theme = Theme.of(context);

    return Column(
      children: [
        _lastReadCard(context, provider),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
          child: Row(
            children: [
              Expanded(
                child: SegmentedButton<bool>(
                  segments: [
                    ButtonSegment(value: false, label: Text(context.tr('Surah', 'السور'))),
                    ButtonSegment(value: true, label: Text(context.tr('Juz', 'الأجزاء'))),
                  ],
                  selected: {_showJuz},
                  onSelectionChanged: (s) => setState(() => _showJuz = s.first),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: context.tr('Search', 'بحث'),
                icon: const Icon(Icons.search),
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SearchScreen())),
              ),
              IconButton(
                tooltip: context.tr('Bookmarks', 'العلامات'),
                icon: const Icon(Icons.bookmark_outline),
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BookmarksScreen())),
              ),
              IconButton(
                tooltip: context.tr('Go to Page / Juz / Surah / Ayah', 'الانتقال إلى صفحة أو جزء أو سورة أو آية'),
                icon: const Icon(Icons.map_outlined),
                onPressed: () => _showGoToDialog(context, provider),
              ),
            ],
          ),
        ),
        Expanded(
          child: _showJuz
              ? const JuzListBody()
              : ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  itemCount: surahs.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final s = surahs[index];
                    final idx = s['index'] as int;
                    final label = provider.service.getPlaceLabel(idx);
                    final range = provider.service.getSurahPageRange(idx);
                    return Card(
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: theme.colorScheme.surfaceContainerHigh,
                          child: Text('$idx', style: theme.textTheme.labelLarge),
                        ),
                        title: Text('${s['index']}. ${context.isArabic ? s['name'] : s['englishName']}'),
                        subtitle: Text(context.tr(
                          '${s['name']} • ${s['verses']} verses • $label • p.${range.start}-${range.end}',
                          '${s['verses']} ${((s['verses'] as int) % 100) >= 3 && ((s['verses'] as int) % 100) <= 10 ? 'آيات' : 'آية'} • ${label == 'Madani' ? 'مدنية' : 'مكية'} • ص ${range.start}-${range.end}',
                        )),
                        trailing: Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                          IconButton(
                            tooltip: context.tr('Open on Quran.com', 'فتح في Quran.com'),
                            icon: const Icon(Icons.open_in_new),
                            onPressed: () => _openSurahURL(idx),
                          ),
                          const Icon(Icons.chevron_right),
                        ]),
                        onTap: () {
                          final page = s['startPage'] as int;
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ChangeNotifierProvider.value(
                                value: provider,
                                child: QuranReaderScreen(startPage: page),
                              ),
                            ),
                          );
                        },
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Future<void> _showGoToDialog(BuildContext context, QuranProvider provider) async {
    final juzCtrl = TextEditingController();
    final surahCtrl = TextEditingController();
    final ayahCtrl = TextEditingController();
    final pageCtrl = TextEditingController();

    await showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: Text(context.tr('Go To', 'الانتقال إلى')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: pageCtrl,
                decoration: InputDecoration(labelText: context.tr('Page (1-604)', 'الصفحة (1-604)')),
              ),
              TextField(
                controller: juzCtrl,
                decoration: InputDecoration(labelText: context.tr('Juz (1-30)', 'الجزء (1-30)')),
                keyboardType: TextInputType.number,
              ),
              TextField(
                controller: surahCtrl,
                decoration: InputDecoration(labelText: context.tr('Surah (1-114)', 'السورة (1-114)')),
                keyboardType: TextInputType.number,
              ),
              TextField(
                controller: ayahCtrl,
                decoration: InputDecoration(labelText: context.tr('Ayah (optional)', 'الآية (اختياري)')),
                keyboardType: TextInputType.number,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(context.tr('Cancel', 'إلغاء')),
            ),
            TextButton(
              onPressed: () {
                final page = int.tryParse(pageCtrl.text);
                final juz = int.tryParse(juzCtrl.text);
                final surah = int.tryParse(surahCtrl.text);
                final ayah = int.tryParse(ayahCtrl.text);

                int? targetPage;
                if (page != null && page >= 1 && page <= 604) {
                  targetPage = page;
                } else if (juz != null && juz >= 1 && juz <= 30) {
                  targetPage = provider.service.getFirstPageOfJuz(juz);
                } else if (surah != null && surah >= 1 && surah <= 114) {
                  final v = (ayah != null && ayah >= 1) ? ayah : 1;
                  targetPage = quran.getPageNumber(surah, v);
                }

                if (targetPage != null) {
                  Navigator.pop(ctx);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ChangeNotifierProvider.value(
                        value: provider,
                        child: QuranReaderScreen(startPage: targetPage!),
                      ),
                    ),
                  );
                }
              },
              child: Text(context.tr('Go', 'انتقال')),
            ),
          ],
        );
      },
    );
  }

  Widget _lastReadCard(BuildContext context, QuranProvider provider) {
    final last = provider.currentPage; // already restored on provider init
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ChangeNotifierProvider.value(
                value: provider,
                child: QuranReaderScreen(startPage: last),
              ),
            ),
          );
        },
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
                    Row(
                      children: [
                        Icon(Icons.menu_book, size: 14, color: colorScheme.onPrimary.withValues(alpha: 0.7)),
                        const SizedBox(width: 6),
                        Text(
                          context.tr('LAST READ', 'آخر قراءة'),
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: colorScheme.onPrimary.withValues(alpha: 0.7),
                            letterSpacing: context.isArabic ? 0 : 1.5,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      provider.service.getPageSurahInfo(last)[context.isArabic ? 'name' : 'englishName'] as String,
                      style: theme.textTheme.titleLarge?.copyWith(color: colorScheme.onPrimary, fontWeight: FontWeight.w700),
                    ),
                    Text(
                      context.tr('Page $last', 'صفحة $last'),
                      style: theme.textTheme.bodyMedium?.copyWith(color: colorScheme.onPrimary.withValues(alpha: 0.7)),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(color: colorScheme.onPrimary, borderRadius: BorderRadius.circular(999)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(context.tr('Continue', 'متابعة'), style: theme.textTheme.labelLarge?.copyWith(color: colorScheme.primaryContainer)),
                    Icon(Icons.arrow_forward, size: 16, color: colorScheme.primaryContainer),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openSurahURL(int surah) async {
    final uri = Uri.parse(quran.getSurahURL(surah));
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }
}
