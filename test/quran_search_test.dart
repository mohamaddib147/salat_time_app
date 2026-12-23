import 'package:flutter_test/flutter_test.dart';
import 'package:quran/quran.dart' as quran;
import 'package:salat_time/quran/quran_service.dart';

void main() {
  final service = QuranService();
  bool finds(String query, int surah, int ayah) => service
      .search(query, max: 10000)
      .any((r) => r['surah'] == surah && r['ayah'] == ayah);

  test('normally typed Arabic matches the Uthmani text', () {
    expect(finds('الله', 1, 1), isTrue);
    expect(finds('الرحمن', 1, 1), isTrue);
    expect(finds('العالمين', 1, 2), isTrue);
    expect(finds('رب العالمين', 1, 2), isTrue);
    expect(finds('الصلاة', 2, 3), isTrue);
    expect(finds('يا أيها الناس', 2, 21), isTrue);
    expect(finds('رَبِّ', 1, 2), isTrue);
    expect(finds('إبراهيم', 2, 124), isTrue);
    expect(finds('النبيين', 2, 61), isTrue);
    expect(finds('الليل', 2, 164), isTrue);
  });

  test('results show the Quran text exactly as stored', () {
    final first = service.search('الرحمن').first;
    expect(first['text'], quran.getVerse(1, 1, verseEndSymbol: false));
  });

  test('empty and non-matching queries return nothing', () {
    expect(service.search('  '), isEmpty);
    expect(service.search('َ'), isEmpty);
    expect(service.search('zzz'), isEmpty);
  });
}
