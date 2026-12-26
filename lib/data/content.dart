import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import '../models/models.dart';

/// Loads the bundled static content (books, curriculum, wird, accounts).
/// Call [ContentRepo.load] once at startup.
class ContentRepo {
  static late List<Cat> bookCats;
  static late List<Book> books;

  static late List<Cat> plCats;
  static late Map<String, Map<String, dynamic>> plChannels;
  static late Map<String, Map<String, dynamic>> plLevels;
  static late List<Playlist> playlists;

  static late List<Wird> wird;

  static late List<Quote> quotes;

  static late List<Account> youtube;
  static late List<Account> instagram;

  static late List<Dhikr> adhkarMorning;
  static late List<Dhikr> adhkarEvening;
  static late List<Dhikr> adhkarAfterPrayer;
  static late List<Dhikr> adhkarSleep;

  /// The App Store asks us to confirm the rights to everything we show, so the
  /// iPhone app lists only books that allow sharing until publishers reply.
  static bool get openBooksOnly => defaultTargetPlatform == TargetPlatform.iOS;

  static Future<void> load() async {
    final booksJson =
        jsonDecode(await rootBundle.loadString('assets/data/books.json'));
    bookCats = (booksJson['cats'] as List).map((e) => Cat.fromJson(e)).toList();
    books = (booksJson['books'] as List).map((e) => Book.fromJson(e)).toList();
    if (openBooksOnly) {
      books = books.where((b) => b.open).toList();
      bookCats = bookCats.where((c) => booksByCat(c.key).isNotEmpty).toList();
    }

    final cur =
        jsonDecode(await rootBundle.loadString('assets/data/curriculum.json'));
    plCats = (cur['cats'] as List).map((e) => Cat.fromJson(e)).toList();
    plChannels = (cur['channels'] as Map).map(
        (k, v) => MapEntry(k as String, Map<String, dynamic>.from(v as Map)));
    plLevels = (cur['levels'] as Map).map(
        (k, v) => MapEntry(k as String, Map<String, dynamic>.from(v as Map)));
    playlists =
        (cur['playlists'] as List).map((e) => Playlist.fromJson(e)).toList();

    final wj = jsonDecode(await rootBundle.loadString('assets/data/wird.json'));
    wird = (wj as List).map((e) => Wird.fromJson(e)).toList();

    final qj =
        jsonDecode(await rootBundle.loadString('assets/data/quotes.json'));
    quotes = (qj as List).map((e) => Quote.fromJson(e)).toList();

    final acc =
        jsonDecode(await rootBundle.loadString('assets/data/accounts.json'));
    youtube =
        (acc['youtube'] as List).map((e) => Account.fromJson(e)).toList();
    instagram =
        (acc['instagram'] as List).map((e) => Account.fromJson(e)).toList();

    final adh =
        jsonDecode(await rootBundle.loadString('assets/data/adhkar.json'));
    adhkarMorning =
        (adh['morning'] as List).map((e) => Dhikr.fromJson(e)).toList();
    adhkarEvening =
        (adh['evening'] as List).map((e) => Dhikr.fromJson(e)).toList();
    adhkarAfterPrayer =
        (adh['afterPrayer'] as List).map((e) => Dhikr.fromJson(e)).toList();
    adhkarSleep =
        (adh['sleep'] as List).map((e) => Dhikr.fromJson(e)).toList();
  }

  static Book? bookById(int id) {
    for (final b in books) {
      if (b.id == id) return b;
    }
    return null;
  }

  /// Today's wird. The list and the day count match the website (lib/wird.js),
  /// so both show the same item.
  static Wird wirdOfToday() => wirdForDate(DateTime.now());

  /// Counts days continuously (not from 1 January), so nothing repeats until
  /// the whole list has been shown.
  static Wird wirdForDate(DateTime d) => wird[wirdDay(d) % wird.length];

  static int wirdDay(DateTime d) =>
      DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/
      Duration.millisecondsPerDay;

  /// Quote of the day (from Sheikh Ali's books). Same pick as the website
  /// (components/DailyQuote.jsx): only quotes that exist in both languages, so
  /// the site and the app show the same one in Arabic and in English.
  static Quote? quoteOfToday() {
    final both = quotes.where((q) => q.en.isNotEmpty).toList();
    if (both.isEmpty) return null;
    return both[wirdDay(DateTime.now()) % both.length];
  }

  static List<Book> booksByCat(String cat) =>
      cat == 'all' ? books : books.where((b) => b.cat == cat).toList();

  static List<Playlist> playlistsBySci(String sci) =>
      sci == 'all' ? playlists : playlists.where((p) => p.sci == sci).toList();

  static int playlistCountBySci(String sci) => playlistsBySci(sci).length;
}
