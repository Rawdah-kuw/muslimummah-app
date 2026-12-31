import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app_state.dart';
import 'config.dart';
import 'theme.dart';
import 'data/content.dart';
import 'services/prefs.dart';
import 'services/notification_service.dart';
import 'services/prayer_service.dart';
import 'screens/language_screen.dart';
import 'widgets/root_nav.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Prefs.init();
  await AppState.I.load();
  await ContentRepo.load();
  await Supabase.initialize(
    url: Config.supabaseUrl,
    anonKey: Config.supabaseAnonKey,
  );
  // Show the UI immediately, then top up the reminders in the background.
  runApp(const MuslimUmmahApp());
  _refreshReminders();
  // A phone can keep the app in memory for days, so top up on return as well.
  var last = DateTime.now();
  AppLifecycleListener(onResume: () {
    final now = DateTime.now();
    if (now.day == last.day && now.difference(last).inHours < 24) return;
    last = now;
    _refreshReminders();
  });
}

/// Refreshes scheduled reminders AFTER the app is running, fully guarded so a
/// notification/plugin/timezone error can never block or crash startup.
/// (A crash here before runApp() would freeze the app on every launch — and,
/// with the setting restored by Android backup, even after a reinstall.)
Future<void> _refreshReminders() async {
  try {
    await NotificationService.init();
    if (Prefs.getBool('notif_wird', false)) {
      await NotificationService.scheduleWird(
        Prefs.getInt('notif_wird_h', 7),
        Prefs.getInt('notif_wird_m', 0),
        AppState.I.lang == 'ar',
      );
    }
    if (Prefs.getBool('notif_prayers', false)) {
      // If this fails (no internet), the days already scheduled stay.
      final days = await PrayerService.upcoming(NotificationService.prayerDays);
      if (Prefs.getBool('notif_prayers', false)) {
        await NotificationService.schedulePrayers(
            days, AppState.I.lang == 'ar');
      }
    }
  } catch (_) {/* reminders are best-effort — never let them break the app */}
}

class MuslimUmmahApp extends StatelessWidget {
  const MuslimUmmahApp({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: AppState.I,
      builder: (context, _) {
        return MaterialApp(
          title: 'Muslim Ummah',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: AppState.I.themeMode,
          locale: AppState.I.locale,
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: AppState.I.askLang ? const LanguageScreen() : RootNav(),
        );
      },
    );
  }
}
