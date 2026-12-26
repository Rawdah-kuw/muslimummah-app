import 'dart:convert';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'prefs.dart';

/// Today's prayer times + Hijri date from the free Aladhan API.
/// Defaults to Kuwait City (calculation method 9 = Kuwait). Cached per day so
/// it also works offline after the first fetch.
class PrayerData {
  final Map<String, String> timings; // e.g. {"Fajr": "04:12", ...}
  final String hijriAr; // e.g. "١٥ محرم ١٤٤٧هـ"
  final String hijriEn; // e.g. "15 Muharram 1447 AH"
  final String gregorian; // e.g. "20-07-2026"
  final String city;

  PrayerData(
      this.timings, this.hijriAr, this.hijriEn, this.gregorian, this.city);

  /// The Hijri date in the current language.
  String hijri(bool ar) => ar ? hijriAr : hijriEn;

  /// Format a 24h "HH:MM" time as a 12-hour clock (e.g. "3:31 PM" / "٣:٣١ م").
  static String time12(String hhmm, bool ar) {
    final p = hhmm.split(':');
    if (p.length < 2) return hhmm;
    final h = int.tryParse(p[0]) ?? 0;
    final m = p[1];
    final pm = h >= 12;
    var h12 = h % 12;
    if (h12 == 0) h12 = 12;
    final suffix = ar ? (pm ? 'م' : 'ص') : (pm ? 'PM' : 'AM');
    return '$h12:$m $suffix';
  }

  static const order = ['Fajr', 'Sunrise', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'];
  static const labelAr = {
    'Fajr': 'الفجر',
    'Sunrise': 'الشروق',
    'Dhuhr': 'الظهر',
    'Asr': 'العصر',
    'Maghrib': 'المغرب',
    'Isha': 'العشاء',
  };
  static const labelEn = {
    'Fajr': 'Fajr',
    'Sunrise': 'Sunrise',
    'Dhuhr': 'Dhuhr',
    'Asr': 'Asr',
    'Maghrib': 'Maghrib',
    'Isha': 'Isha',
  };

  Map<String, dynamic> toJson() => {
        'timings': timings,
        'hijriAr': hijriAr,
        'hijriEn': hijriEn,
        'gregorian': gregorian,
        'city': city,
      };

  factory PrayerData.fromJson(Map j) => PrayerData(
        Map<String, String>.from(j['timings']),
        j['hijriAr'] as String,
        (j['hijriEn'] ?? j['hijriAr'] ?? '') as String,
        j['gregorian'] as String,
        (j['city'] ?? 'Kuwait City') as String,
      );
}

/// One day's prayer times, as used for the reminders.
class PrayerDay {
  final DateTime date;
  final Map<String, String> timings; // {"Fajr": "04:12", ...}
  final String timezone; // e.g. "Asia/Kuwait"
  PrayerDay(this.date, this.timings, this.timezone);
}

class PrayerService {
  static const _city = 'Kuwait City';
  static const _country = 'Kuwait';
  static const _method = 9; // Kuwait

  static Future<PrayerData> today({bool forceRefresh = false}) async {
    final todayKey = _dateKey();
    if (!forceRefresh &&
        Prefs.getString('prayer_date', '') == todayKey &&
        Prefs.getString('prayer_cache', '').isNotEmpty) {
      try {
        return PrayerData.fromJson(
            jsonDecode(Prefs.getString('prayer_cache', '')) as Map);
      } catch (_) {/* fall through to fetch */}
    }

    // Prefer the device's own location (correct anywhere); fall back to Kuwait.
    Position? pos;
    try {
      pos = await _position();
    } catch (_) {/* fall back to Kuwait */}

    // Ask for the phone's own date: without one the service may still be on
    // yesterday just after midnight.
    final n = DateTime.now();
    final day =
        '${n.day.toString().padLeft(2, '0')}-${n.month.toString().padLeft(2, '0')}-${n.year}';
    final Uri url;
    if (pos != null) {
      // Two decimals (about 1 km) is enough for prayer times and keeps the
      // exact location on the phone. No method is named, so the service uses
      // the one followed in that country (Kuwait's in Kuwait, and so on).
      url = Uri.parse(
          'https://api.aladhan.com/v1/timings/$day?latitude=${pos.latitude.toStringAsFixed(2)}&longitude=${pos.longitude.toStringAsFixed(2)}');
    } else {
      url = Uri.parse(
          'https://api.aladhan.com/v1/timingsByCity/$day?city=$_city&country=$_country&method=$_method');
    }
    final resp = await http.get(url).timeout(const Duration(seconds: 20));
    if (resp.statusCode != 200) {
      throw Exception('prayer fetch failed');
    }
    final data = (jsonDecode(resp.body) as Map)['data'] as Map;
    final rawTimings = Map<String, dynamic>.from(data['timings'] as Map);
    final timings = <String, String>{};
    for (final k in PrayerData.order) {
      final v = (rawTimings[k] ?? '').toString();
      timings[k] = v.split(' ').first; // strip " (+03)"
    }
    final hijri = data['date']['hijri'] as Map;
    final hijriAr =
        '${hijri['day']} ${hijri['month']['ar']} ${hijri['year']}هـ';
    final hijriEn =
        '${hijri['day']} ${hijri['month']['en']} ${hijri['year']} AH';
    final greg = (data['date']['gregorian']['date'] ?? '').toString();

    // Label the city: from the location's timezone, else the Kuwait fallback.
    var city = _city;
    if (pos != null) {
      final tz = (data['meta']?['timezone'] ?? '').toString();
      if (tz.contains('/')) city = tz.split('/').last.replaceAll('_', ' ');
    }

    final pd = PrayerData(timings, hijriAr, hijriEn, greg, city);
    await Prefs.setString('prayer_cache', jsonEncode(pd.toJson()));
    await Prefs.setString('prayer_date', todayKey);
    return pd;
  }

  static String _dmy(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}-${d.month.toString().padLeft(2, '0')}-${d.year}';

  /// Each day's own times for [days] days starting today, for the reminders.
  static Future<List<PrayerDay>> upcoming(int days) async {
    Position? pos;
    try {
      pos = await _position();
    } catch (_) {/* fall back to Kuwait */}
    final n = DateTime.now();
    final range =
        'from/${_dmy(n)}/to/${_dmy(DateTime(n.year, n.month, n.day + days - 1))}';
    final url = Uri.parse(pos != null
        ? 'https://api.aladhan.com/v1/calendar/$range?latitude=${pos.latitude.toStringAsFixed(2)}&longitude=${pos.longitude.toStringAsFixed(2)}'
        : 'https://api.aladhan.com/v1/calendarByCity/$range?city=$_city&country=$_country&method=$_method');
    final resp = await http.get(url).timeout(const Duration(seconds: 20));
    if (resp.statusCode != 200) throw Exception('prayer fetch failed');
    return parseCalendar(resp.body);
  }

  static List<PrayerDay> parseCalendar(String body) {
    final out = <PrayerDay>[];
    for (final d in (jsonDecode(body) as Map)['data'] as List) {
      final p = (d['date']['gregorian']['date'] as String)
          .split('-')
          .map(int.parse)
          .toList();
      final raw = d['timings'] as Map;
      out.add(PrayerDay(
        DateTime(p[2], p[1], p[0]),
        {
          for (final k in PrayerData.order)
            k: (raw[k] ?? '').toString().split(' ').first,
        },
        (d['meta']?['timezone'] ?? '').toString(),
      ));
    }
    if (out.isEmpty) throw Exception('no prayer times');
    return out;
  }

  /// The device's current position, or null if location is off / denied /
  /// unavailable — in which case callers fall back to Kuwait City.
  static Future<Position?> _position() async {
    if (!await Geolocator.isLocationServiceEnabled()) return null;
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.denied ||
        perm == LocationPermission.deniedForever) {
      return null;
    }
    return Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.low),
    ).timeout(const Duration(seconds: 8));
  }

  static String _dateKey() {
    final n = DateTime.now();
    // "b" drops times saved by versions that used one method everywhere.
    return '${n.year}-${n.month}-${n.day}b';
  }

  /// Minutes-since-midnight for an "HH:MM" string.
  static int _mins(String hhmm) {
    final p = hhmm.split(':');
    if (p.length < 2) return 0;
    return (int.tryParse(p[0]) ?? 0) * 60 + (int.tryParse(p[1]) ?? 0);
  }

  /// Returns the key of the next upcoming prayer and its time string.
  static MapEntry<String, String>? nextPrayer(PrayerData d) {
    final now = DateTime.now();
    final nowM = now.hour * 60 + now.minute;
    for (final k in PrayerData.order) {
      if (k == 'Sunrise') continue;
      final t = d.timings[k];
      if (t == null) continue;
      if (_mins(t) > nowM) return MapEntry(k, t);
    }
    // after Isha → next is Fajr tomorrow
    final f = d.timings['Fajr'];
    return f == null ? null : MapEntry('Fajr', f);
  }
}
