import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:quran/quran.dart' as quran;
import 'quran_provider.dart';
import 'quran_reader_screen.dart';
import '../widgets/app_background.dart';
import '../l10n.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _controller = TextEditingController();
  String _q = '';
  bool _arabic = true;
  Timer? _debounce;
  List<Map<String, dynamic>> _results = [];
  static const _limit = 100;

  // Searching waits for a pause in typing, and never runs during build.
  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () => _search(value));
  }

  void _search(String value) {
    _debounce?.cancel();
    final provider = context.read<QuranProvider>();
    setState(() {
      _q = value.trim();
      // One extra result tells us whether there are more than the limit.
      _results =
          _arabic
              ? provider.service.search(_q, max: _limit + 1)
              : provider.service.searchInTranslation(
                _q,
                provider.translationCode,
                max: _limit + 1,
              );
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<QuranProvider>();
    final results = _results.take(_limit).toList();

    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _controller,
          decoration: InputDecoration(
            hintText: _arabic
                ? context.tr('Search the Quran (Arabic)…', 'ابحث في المصحف (عربي)…')
                : context.tr('Search in translation…', 'ابحث في الترجمة…'),
            border: InputBorder.none,
          ),
          textDirection: _arabic ? TextDirection.rtl : TextDirection.ltr,
          textInputAction: TextInputAction.search,
          onChanged: _onChanged,
          onSubmitted: _search,
        ),
        actions: [
          IconButton(
            tooltip: _arabic
                ? context.tr('Arabic Text', 'النص العربي')
                : context.tr('Translations', 'الترجمات'),
            icon: Icon(_arabic ? Icons.translate : Icons.g_translate),
            onPressed: () {
              _arabic = !_arabic;
              _search(_controller.text);
            },
          ),
        ],
      ),
      body: AppBackground(
        child: _q.isEmpty
          ? Center(child: Text(context.tr('Type to search', 'اكتب للبحث')))
          : ListView.separated(
              itemCount: results.length + 1,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, i) {
                if (i == 0) {
                  return ListTile(
                    tileColor: Theme.of(context).colorScheme.primary.withValues(alpha: 0.06),
                    title: Text(
                      '${context.tr('Matches', 'النتائج')}: ${results.length}${_results.length > _limit ? '+' : ''}',
                    ),
                    subtitle: Text(_arabic
                        ? context.tr('Arabic text', 'النص العربي')
                        : '${context.tr('Translation', 'الترجمة')}: ${provider.translationCode}'),
                  );
                }
                final r = results[i - 1];
                final text = r['text'] as String;
                final surah = r['surah'] as int;
                final ayah = r['ayah'] as int;
                final page = r['page'] as int;
                return ListTile(
                  title: Text(
                    text,
                    textDirection: _arabic ? TextDirection.rtl : TextDirection.ltr,
                  ),
                  subtitle: Text(context.tr(
                    'Surah $surah • Ayah $ayah • Page $page',
                    'سورة $surah • آية $ayah • صفحة $page',
                  )),
                  trailing: IconButton(
                    tooltip: context.tr('Open on Quran.com', 'فتح في Quran.com'),
                    icon: const Icon(Icons.open_in_new),
                    onPressed: () async {
                      final uri = Uri.parse(quran.getVerseURL(surah, ayah));
                      if (await canLaunchUrl(uri)) {
                        await launchUrl(uri, mode: LaunchMode.externalApplication);
                      }
                    },
                  ),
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
                );
              },
            ),
      ),
    );
  }
}
