import 'package:shared_preferences/shared_preferences.dart';

/// Thin synchronous-ish wrapper around SharedPreferences.
/// Call [Prefs.init] once at startup.
class Prefs {
  static late SharedPreferences _p;

  static Future<void> init() async {
    _p = await SharedPreferences.getInstance();
  }

  static String getString(String key, String fallback) =>
      _p.getString(key) ?? fallback;

  static Future<void> setString(String key, String value) =>
      _p.setString(key, value);

  static bool getBool(String key, bool fallback) =>
      _p.getBool(key) ?? fallback;

  static Future<void> setBool(String key, bool value) =>
      _p.setBool(key, value);

  static int getInt(String key, int fallback) => _p.getInt(key) ?? fallback;

  static Future<void> setInt(String key, int value) => _p.setInt(key, value);

  // Curriculum progress: a set of completed playlist ids.
  static Set<int> completedPlaylists() {
    final list = _p.getStringList('mu_progress') ?? [];
    return list.map(int.tryParse).whereType<int>().toSet();
  }

  static Future<void> setPlaylistDone(int id, bool done) async {
    final set = completedPlaylists();
    if (done) {
      set.add(id);
    } else {
      set.remove(id);
    }
    await _p.setStringList('mu_progress', set.map((e) => e.toString()).toList());
  }

  // Bookmarked book ids.
  static Set<int> bookmarks() {
    final list = _p.getStringList('mu_bookmarks') ?? [];
    return list.map(int.tryParse).whereType<int>().toSet();
  }

  static bool isBookmarked(int id) => bookmarks().contains(id);

  static Future<void> setBookmark(int id, bool on) async {
    final set = bookmarks();
    if (on) {
      set.add(id);
    } else {
      set.remove(id);
    }
    await _p.setStringList('mu_bookmarks', set.map((e) => e.toString()).toList());
  }

  // Tasbih running total.
  static int tasbihTotal() => _p.getInt('mu_tasbih_total') ?? 0;
  static Future<void> setTasbihTotal(int n) => _p.setInt('mu_tasbih_total', n);

  // Mushaf: last page read, and whether the app was closed inside it.
  static int quranPage() => _p.getInt('mu_quran_page') ?? 1;
  static Future<void> setQuranPage(int n) => _p.setInt('mu_quran_page', n);
  static bool quranOpen() => _p.getBool('mu_quran_open') ?? false;
  static Future<void> setQuranOpen(bool on) => _p.setBool('mu_quran_open', on);

  // Last opened book (for "continue reading").
  static int lastBook() => _p.getInt('mu_last_book') ?? -1;
  static Future<void> setLastBook(int id) => _p.setInt('mu_last_book', id);
}
