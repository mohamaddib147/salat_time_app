import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:quran/quran.dart' as quran;
import 'quran_provider.dart';
import 'quran_reader_screen.dart';
import '../widgets/app_background.dart';
import '../l10n.dart';

/// A small, deliberately non-exhaustive set of well-known named verses.
/// Extend as desired - there's no attempt here to be a complete database.
const Map<(int, int), (String, String)> _namedVerses = {
  (2, 255): ('Ayat al-Kursi', 'آية الكرسي'),
  (24, 35): ('Ayat an-Nur', 'آية النور'),
};

const List<Color> _accentPalette = [
  Color(0xFFD4AF37), // gold
  Color(0xFF95D3BA), // mint
  Color(0xFF52C1C8), // teal
];

class BookmarksScreen extends StatelessWidget {
  const BookmarksScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<QuranProvider>(
      builder: (context, provider, _) {
        final items = provider.verseBookmarks;
        final theme = Theme.of(context);
        return Scaffold(
          appBar: AppBar(title: Text(context.tr('Bookmarks', 'العلامات'))),
          body: AppBackground(
            child: items.isEmpty
                ? Center(
                    child: Text(
                      context.tr('No bookmarks yet', 'لا توجد علامات بعد'),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                    itemCount: items.length,
                    itemBuilder: (context, index) {
                      final (surah, ayah) = items[index];
                      final named = _namedVerses[(surah, ayah)];
                      final label = named == null ? null : context.tr(named.$1, named.$2);
                      final ayahText = context.tr('Ayah $ayah', 'آية $ayah');
                      final text = quran.getVerse(surah, ayah, verseEndSymbol: false);
                      final accent = _accentPalette[index % _accentPalette.length];
                      final page = quran.getPageNumber(surah, ayah);

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Material(
                          color: Colors.transparent,
                          borderRadius: BorderRadius.circular(16),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () {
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
                            child: Container(
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(16),
                            border: BorderDirectional(start: BorderSide(color: accent, width: 4)),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Icon(Icons.bookmark, size: 16, color: accent),
                                          const SizedBox(width: 6),
                                          Text(
                                            context.isArabic ? quran.getSurahNameArabic(surah) : quran.getSurahName(surah),
                                            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                                          ),
                                        ],
                                      ),
                                      Text(
                                        label != null ? '$ayahText • $label' : ayahText,
                                        style: theme.textTheme.bodySmall?.copyWith(
                                          color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      Text(
                                        text,
                                        textDirection: TextDirection.rtl,
                                        textAlign: TextAlign.right,
                                        style: theme.textTheme.headlineSmall?.copyWith(height: 1.7),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline),
                                  tooltip: context.tr('Remove bookmark', 'إزالة العلامة'),
                                  onPressed: () => provider.removeVerseBookmark(surah, ayah),
                                ),
                              ],
                            ),
                          ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        );
      },
    );
  }
}
