import 'package:flutter/material.dart';
import '../app_state.dart';
import '../screens/home_screen.dart';
import '../screens/library_screen.dart';
import '../screens/curriculum_screen.dart';
import '../screens/search_screen.dart';
import '../screens/rawdah_screen.dart';
import '../screens/quran_screen.dart';
import '../services/prefs.dart';

class RootNav extends StatefulWidget {
  const RootNav({super.key});
  @override
  State<RootNav> createState() => _RootNavState();
}

class _RootNavState extends State<RootNav> {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    // Closed while reading the mushaf → reopen on the same page.
    if (Prefs.quranOpen()) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) QuranScreen.open(context);
      });
    }
  }

  void _goTab(int i) => setState(() => _index = i);

  String _titleFor(int i) {
    switch (i) {
      case 0:
        return tr('أمة الإسلام', 'Muslim Ummah');
      case 1:
        return tr('المكتبة', 'Library');
      case 2:
        return tr('المنهج', 'Curriculum');
      case 3:
        return tr('ابحث وتعلّم', 'Search & Learn');
      default:
        return tr('روضة', 'Rawdah');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_titleFor(_index)),
        actions: [
          IconButton(
            tooltip: tr('اللغة', 'Language'),
            onPressed: () => AppState.I.toggleLang(),
            icon: Text(
              AppState.I.lang == 'ar' ? 'EN' : 'ع',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
          ),
          IconButton(
            tooltip: tr('الوضع الليلي', 'Dark mode'),
            onPressed: () => AppState.I.toggleTheme(),
            icon: Icon(AppState.I.themeMode == ThemeMode.dark
                ? Icons.light_mode_outlined
                : Icons.dark_mode_outlined),
          ),
        ],
      ),
      body: IndexedStack(
        index: _index,
        // NOTE: these must NOT be const — they read AppState.I.lang directly,
        // so they need to rebuild when the language is toggled.
        children: [
          HomeScreen(onTab: _goTab),
          LibraryScreen(),
          CurriculumScreen(),
          SearchScreen(),
          RawdahScreen(),
        ],
      ),
      bottomNavigationBar: NavigationBarTheme(
        data: NavigationBarThemeData(
          // Keep long labels (e.g. "Curriculum") on a single line.
          labelTextStyle: WidgetStateProperty.all(
            const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
          ),
        ),
        child: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.home_outlined),
            selectedIcon: const Icon(Icons.home_rounded),
            label: tr('الرئيسية', 'Home'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.menu_book_outlined),
            selectedIcon: const Icon(Icons.menu_book_rounded),
            label: tr('المكتبة', 'Library'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.school_outlined),
            selectedIcon: const Icon(Icons.school_rounded),
            label: tr('المنهج', 'Courses'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.search_outlined),
            selectedIcon: const Icon(Icons.search_rounded),
            label: tr('ابحث', 'Search'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.spa_outlined),
            selectedIcon: const Icon(Icons.spa_rounded),
            label: tr('روضة', 'Rawdah'),
          ),
        ],
        ),
      ),
    );
  }
}
