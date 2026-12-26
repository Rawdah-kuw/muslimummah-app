import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import '../data/content.dart';
import 'prayer_service.dart';

/// Local daily reminders: wird, morning adhkar, evening adhkar, Rawdah lessons.
class NotificationService {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  // Fixed notification ids.
  static const idWird = 1;
  static const idMorning = 2;
  static const idEvening = 3;
  static const idRawdah = 4;

  static Future<void> init() async {
    if (_ready) return;
    tzdata.initializeTimeZones();
    try {
      tz.setLocalLocation(tz.getLocation('Asia/Kuwait'));
    } catch (_) {/* fallback to UTC */}

    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const ios = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    await _plugin.initialize(
        const InitializationSettings(android: android, iOS: ios));
    _ready = true;
  }

  static Future<void> requestPermissions() async {
    await _plugin
        .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>()
        ?.requestPermissions(alert: true, badge: true, sound: true);
    await _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
  }

  // Show alerts even while the app is in the foreground (iOS suppresses them
  // by default).
  static const _iosDetails = DarwinNotificationDetails(
    presentAlert: true,
    presentBadge: true,
    presentSound: true,
  );

  static final _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'mu_daily',
      'التذكيرات اليومية',
      channelDescription: 'تذكيرات الوِرد والأذكار والدروس',
      importance: Importance.high,
      priority: Priority.high,
    ),
    iOS: _iosDetails,
  );

  static tz.TZDateTime _nextTime(int hour, int minute) {
    final now = tz.TZDateTime.now(tz.local);
    var d = tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
    if (d.isBefore(now)) d = d.add(const Duration(days: 1));
    return d;
  }

  static Future<void> scheduleDaily(
      int id, int hour, int minute, String title, String body) async {
    await init();
    await _plugin.zonedSchedule(
      id,
      title,
      body,
      _nextTime(hour, minute),
      _details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  static Future<void> cancel(int id) async {
    await init();
    await _plugin.cancel(id);
  }

  /// Fire an immediate notification so the user can confirm that permission is
  /// granted and reminders will actually be delivered on this device.
  static Future<void> showTest(bool ar) async {
    await init();
    await requestPermissions();
    await _plugin.show(
      999,
      ar ? 'تذكير تجريبي 🌿' : 'Test reminder 🌿',
      ar
          ? 'الإشعارات تعمل — ستصلك التذكيرات في أوقاتها بإذن الله.'
          : 'Notifications work — your reminders will arrive on time.',
      _details,
    );
  }

  // ── Daily Wird: schedule the next 14 days, each with that day's actual
  //    reminder text. Rescheduled on every app start to stay topped up. ──
  static const _wirdBase = 100;
  static const _wirdDays = 14;

  static NotificationDetails _bigText(String body) => NotificationDetails(
        android: AndroidNotificationDetails(
          'mu_daily',
          'التذكيرات اليومية',
          channelDescription: 'تذكيرات الوِرد والأذكار والدروس',
          importance: Importance.high,
          priority: Priority.high,
          styleInformation: BigTextStyleInformation(body),
        ),
        iOS: _iosDetails,
      );

  static Future<void> scheduleWird(int hour, int minute, bool ar) async {
    await init();
    await cancelWird();
    final now = tz.TZDateTime.now(tz.local);
    for (var i = 0; i < _wirdDays; i++) {
      final day = now.add(Duration(days: i));
      final when =
          tz.TZDateTime(tz.local, day.year, day.month, day.day, hour, minute);
      if (when.isBefore(now)) continue; // skip if today's time already passed
      final w =
          ContentRepo.wirdForDate(DateTime(day.year, day.month, day.day));
      final src = ar ? (w.source['ar'] ?? '') : (w.source['en'] ?? '');
      final body = '${ar ? w.ar : w.en}\n$src';
      await _plugin.zonedSchedule(
        _wirdBase + i,
        ar ? 'وِرد اليوم 🌿' : "Today's Wird 🌿",
        body,
        when,
        _bigText(body),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
    }
  }

  static Future<void> cancelWird() async {
    await init();
    for (var i = 0; i < _wirdDays; i++) {
      await _plugin.cancel(_wirdBase + i);
    }
  }

  // ── The five daily prayers, each day at its own time. The coming days are
  //    scheduled ahead and topped up whenever the app is opened. ──
  static const _prayerBase = 200;

  /// Today plus seven full days. iOS keeps at most 64 pending reminders:
  /// 8 × 5 prayers + 14 wird + 3 others = 57.
  static const prayerDays = 8;
  static const _prayerKeys = ['Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'];
  static const _prayerAr = {
    'Fajr': 'الفجر',
    'Dhuhr': 'الظهر',
    'Asr': 'العصر',
    'Maghrib': 'المغرب',
    'Isha': 'العشاء',
  };
  static const _prayerEn = {
    'Fajr': 'Fajr',
    'Dhuhr': 'Dhuhr',
    'Asr': 'Asr',
    'Maghrib': 'Maghrib',
    'Isha': 'Isha',
  };

  /// The reminders still ahead of [now], as (id, prayer key, moment).
  static List<(int, String, tz.TZDateTime)> planPrayers(
      List<PrayerDay> days, tz.TZDateTime now) {
    final out = <(int, String, tz.TZDateTime)>[];
    for (var d = 0; d < days.length && d < prayerDays; d++) {
      final day = days[d];
      // The times are local to the place they were computed for.
      var zone = tz.local;
      try {
        zone = tz.getLocation(day.timezone);
      } catch (_) {/* keep the default */}
      for (var i = 0; i < _prayerKeys.length; i++) {
        final p = (day.timings[_prayerKeys[i]] ?? '').split(':');
        final h = int.tryParse(p[0]);
        final m = p.length < 2 ? null : int.tryParse(p[1]);
        if (h == null || m == null) continue;
        final when = tz.TZDateTime(
            zone, day.date.year, day.date.month, day.date.day, h, m);
        if (!when.isAfter(now)) continue;
        out.add((_prayerBase + d * _prayerKeys.length + i, _prayerKeys[i], when));
      }
    }
    return out;
  }

  /// Replace the prayer reminders with those of [days].
  static Future<void> schedulePrayers(List<PrayerDay> days, bool ar) async {
    await init();
    final plan = planPrayers(days, tz.TZDateTime.now(tz.local));
    await cancelPrayers();
    for (final (id, k, at) in plan) {
      await _plugin.zonedSchedule(
        id,
        ar
            ? '🕌 حان وقت صلاة ${_prayerAr[k]}'
            : '🕌 Time for ${_prayerEn[k]} prayer',
        ar ? 'أقِم الصلاة، أقبِل على ربّك 🤲' : 'It\'s time to pray. 🤲',
        at,
        _details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
    }
  }

  /// Also clears the daily-repeating reminders of earlier versions, which used
  /// the first of these ids.
  static Future<void> cancelPrayers() async {
    await init();
    for (var i = 0; i < prayerDays * _prayerKeys.length; i++) {
      await _plugin.cancel(_prayerBase + i);
    }
  }
}
