import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

typedef VerseRef = (int surah, int ayah);

class QuranStorageService {
  static const _kVerseBookmarksKey = 'quran_verse_bookmarks';
  static const _kLastPageKey = 'quran_last_page';

  Future<List<VerseRef>> loadVerseBookmarks() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kVerseBookmarksKey);
    if (raw == null) return [];
    try {
      final List<dynamic> list = jsonDecode(raw);
      return list
          .map((e) => e as Map<String, dynamic>)
          .map((e) => (e['surah'] as int, e['ayah'] as int))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveVerseBookmarks(List<VerseRef> refs) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(refs.map((r) => {'surah': r.$1, 'ayah': r.$2}).toList());
    await prefs.setString(_kVerseBookmarksKey, encoded);
  }

  Future<int?> loadLastPage() async {
    final prefs = await SharedPreferences.getInstance();
    final v = prefs.getInt(_kLastPageKey);
    return v;
  }

  Future<void> saveLastPage(int page) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kLastPageKey, page);
  }
}
