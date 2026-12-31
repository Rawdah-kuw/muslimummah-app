import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../app_state.dart';
import '../data/quran_index.dart';
import '../services/prefs.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/quran_translation.dart';

/// The Madinah Mushaf (1441 AH, Hafs), shown as the King Fahd Complex's own
/// pages. All pages ship inside the app, so it never needs the internet.
class QuranScreen extends StatefulWidget {
  const QuranScreen({super.key});

  /// Opens the mushaf and remembers that it is open until the reader leaves it.
  static Future<void> open(BuildContext context) async {
    Prefs.setQuranOpen(true);
    await Navigator.push(
        context, MaterialPageRoute(builder: (_) => const QuranScreen()));
    await Prefs.setQuranOpen(false);
  }

  @override
  State<QuranScreen> createState() => _QuranScreenState();
}

class _QuranScreenState extends State<QuranScreen> {
  int _page = Prefs.quranPage().clamp(1, QuranIndex.pageCount);
  late final PageController _pc = PageController(initialPage: _page - 1);
  bool _zoomed = false;
  // The English app can show the meanings in place of the page.
  bool _english =
      AppState.I.lang == 'en' && Prefs.getBool('mu_quran_english', false);

  void _showEnglish(bool on) {
    setState(() {
      _english = on;
      _zoomed = false;
    });
    Prefs.setBool('mu_quran_english', on);
  }

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  void _onPage(int i) {
    setState(() {
      _page = i + 1;
      _zoomed = false;
    });
    Prefs.setQuranPage(_page);
  }

  Future<void> _openIndex() async {
    final page = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _IndexSheet(current: _page),
    );
    if (page != null && mounted) _pc.jumpToPage(page - 1);
  }

  void _showSource() {
    showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('عن هذا المصحف', 'About this mushaf')),
        content: Text(tr(
            'مصحف المدينة النبوية برواية حفص عن عاصم، طبعة 1441هـ. الصفحات من النسخة الرقمية التي أصدرها مجمع الملك فهد لطباعة المصحف الشريف، والتطبيق غير تابع للمجمع.',
            'Madinah Mushaf, narration of Hafs from Asim, 1441 AH edition. The pages come from the digital edition issued by the King Fahd Glorious Qur\'an Printing Complex. This app is not affiliated with the Complex.')),
        actions: [
          TextButton(
            onPressed: () =>
                openUrl(context, 'https://qurancomplex.gov.sa/mushaf-printing'),
            child: Text(tr('موقع المجمع', 'Complex website')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: Text(tr('إغلاق', 'Close')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    // Short surahs share a page: name all that start here, as a reader who
    // picked one of them expects to see it.
    final starting = QuranIndex.surahs.where((s) => s.page == _page);
    final surahs = starting.isEmpty ? [QuranIndex.surahAt(_page)] : starting;
    return Scaffold(
      backgroundColor: dark ? _pageDark : Colors.white,
      appBar: AppBar(
        title: Column(children: [
          Text(surahs.map((s) => tr(s.ar, s.en)).join(tr('، ', ', ')),
              maxLines: 1, overflow: TextOverflow.ellipsis),
          Text(
            tr('الجزء ${QuranIndex.juzAt(_page)} · صفحة $_page',
                'Juz ${QuranIndex.juzAt(_page)} · Page $_page'),
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
          ),
        ]),
        actions: [
          IconButton(
            tooltip: tr('عن هذا المصحف', 'About this mushaf'),
            onPressed: _showSource,
            icon: const Icon(Icons.info_outline),
          ),
          IconButton(
            tooltip: tr('الفهرس', 'Index'),
            onPressed: _openIndex,
            icon: const Icon(Icons.format_list_bulleted),
          ),
        ],
      ),
      bottomNavigationBar: AppState.I.lang != 'en'
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
                child: SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: false, label: Text('Arabic')),
                    ButtonSegment(value: true, label: Text('English meaning')),
                  ],
                  selected: {_english},
                  onSelectionChanged: (s) => _showEnglish(s.first),
                ),
              ),
            ),
      // The mushaf turns right-to-left in both app languages.
      body: SafeArea(
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: PageView.builder(
            controller: _pc,
            itemCount: QuranIndex.pageCount,
            allowImplicitScrolling: true, // keeps the neighbouring pages ready
            physics: _zoomed ? const NeverScrollableScrollPhysics() : null,
            onPageChanged: _onPage,
            itemBuilder: (_, i) => _english
                ? QuranTranslation(key: ValueKey('en${i + 1}'), page: i + 1)
                : _MushafPage(
                    key: ValueKey(i + 1),
                    page: i + 1,
                    dark: dark,
                    onZoom: (z) {
                      if (i + 1 == _page && z != _zoomed) {
                        setState(() => _zoomed = z);
                      }
                    },
                  ),
          ),
        ),
      ),
    );
  }
}

const _pageRatio = 1435 / 2056;

// White after [_night]; the same colours as the website's dark mode.
const _pageDark = Color(0xFF141414);
const _night = ColorFilter.matrix([
  0.4822, -1.2012, -0.1210, 0, 234.6, //
  -0.3578, -0.3612, -0.1210, 0, 234.6, //
  -0.3578, -1.2012, 0.7190, 0, 234.6, //
  0, 0, 0, 1, 0,
]);

/// One page. Pinch or double-tap to zoom.
class _MushafPage extends StatefulWidget {
  final int page;
  final bool dark;
  final ValueChanged<bool> onZoom;
  const _MushafPage(
      {super.key, required this.page, required this.dark, required this.onZoom});

  @override
  State<_MushafPage> createState() => _MushafPageState();
}

class _MushafPageState extends State<_MushafPage> {
  final _tc = TransformationController();
  Offset _tap = Offset.zero;
  bool _zoomed = false;

  @override
  void initState() {
    super.initState();
    _tc.addListener(() {
      final z = _tc.value.getMaxScaleOnAxis() > 1.01;
      if (z == _zoomed) return;
      setState(() => _zoomed = z);
      widget.onZoom(z);
    });
  }

  @override
  void dispose() {
    _tc.dispose();
    super.dispose();
  }

  void _toggleZoom() {
    const s = 2.0;
    _tc.value = _zoomed
        ? Matrix4.identity()
        : (Matrix4.identity()
          ..translate(-_tap.dx * (s - 1), -_tap.dy * (s - 1))
          ..scale(s));
  }

  @override
  Widget build(BuildContext context) {
    Widget image = Image.asset(
      QuranIndex.asset(widget.page),
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      gaplessPlayback: true,
      semanticLabel: tr('صفحة ${widget.page} من المصحف',
          'Mushaf page ${widget.page}'),
    );
    if (widget.dark) image = ColorFiltered(colorFilter: _night, child: image);
    image = AspectRatio(aspectRatio: _pageRatio, child: image);

    return LayoutBuilder(builder: (context, box) {
      // Landscape: full width, scrolled vertically, so the words stay readable.
      if (box.maxWidth > box.maxHeight) {
        return SingleChildScrollView(child: image);
      }
      return GestureDetector(
        onDoubleTapDown: (d) => _tap = d.localPosition,
        onDoubleTap: _toggleZoom,
        child: InteractiveViewer(
          transformationController: _tc,
          maxScale: 4,
          panEnabled: _zoomed,
          child: Center(child: image),
        ),
      );
    });
  }
}

/// Go to a page number, a surah or a juz. Pops with the chosen page.
class _IndexSheet extends StatefulWidget {
  final int current;
  const _IndexSheet({required this.current});

  @override
  State<_IndexSheet> createState() => _IndexSheetState();
}

class _IndexSheetState extends State<_IndexSheet> {
  static const _row = 60.0;
  final _field = TextEditingController();
  String? _error;
  late final _surahs = ScrollController(
      initialScrollOffset:
          (QuranIndex.surahAt(widget.current).n - 1) * _row);
  late final _juz = ScrollController(
      initialScrollOffset: (QuranIndex.juzAt(widget.current) - 1) * _row);

  @override
  void dispose() {
    _field.dispose();
    _surahs.dispose();
    _juz.dispose();
    super.dispose();
  }

  void _submit() {
    // Accept Arabic-Indic digits from an Arabic keyboard.
    final text = _field.text.replaceAllMapped(RegExp('[٠-٩]'),
        (m) => '${m[0]!.codeUnitAt(0) - 0x0660}');
    final n = int.tryParse(text);
    if (n != null && n >= 1 && n <= QuranIndex.pageCount) {
      Navigator.pop(context, n);
    } else {
      setState(() => _error = tr('اكتب رقمًا من 1 إلى 604', 'Enter 1 to 604'));
    }
  }

  Widget _list(ScrollController c, int count, int selected,
      (String, String, int) Function(int) item) {
    return ListView.builder(
      controller: c,
      itemExtent: _row,
      itemCount: count,
      itemBuilder: (_, i) {
        final (title, sub, page) = item(i);
        return ListTile(
          selected: i == selected,
          selectedTileColor: AppColors.sage500.withValues(alpha: 0.15),
          title: Text(title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: sub.isEmpty ? null : Text(sub),
          trailing: Text('$page', style: const TextStyle(fontSize: 14)),
          onTap: () => Navigator.pop(context, page),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final ar = AppState.I.lang == 'ar';
    final heading = Theme.of(context).brightness == Brightness.dark
        ? AppColors.darkHeading
        : AppColors.sage700;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: FractionallySizedBox(
        heightFactor: 0.85,
        child: DefaultTabController(
          length: 2,
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: _field,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.go,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp('[0-9٠-٩]')),
                  LengthLimitingTextInputFormatter(3),
                ],
                onSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  labelText: tr('اذهب إلى صفحة', 'Go to page'),
                  errorText: _error,
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    tooltip: tr('اذهب', 'Go'),
                    onPressed: _submit,
                    icon: const Icon(Icons.check),
                  ),
                ),
              ),
            ),
            TabBar(labelColor: heading, indicatorColor: AppColors.sage600, tabs: [
              Tab(text: tr('السور', 'Surahs')),
              Tab(text: tr('الأجزاء', 'Juz')),
            ]),
            Expanded(
              child: TabBarView(children: [
                _list(_surahs, 114, QuranIndex.surahAt(widget.current).n - 1,
                    (i) {
                  final s = QuranIndex.surahs[i];
                  return (
                    '${s.n}. ${ar ? s.ar : s.en}',
                    tr('آياتها ${s.ayahs}', '${s.ayahs} ayahs'),
                    s.page
                  );
                }),
                _list(_juz, 30, QuranIndex.juzAt(widget.current) - 1, (i) {
                  final p = QuranIndex.juzPages[i];
                  final s = QuranIndex.surahAt(p);
                  return (
                    tr('الجزء ${i + 1}', 'Juz ${i + 1}'),
                    ar ? s.ar : s.en,
                    p
                  );
                }),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
