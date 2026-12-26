import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../app_state.dart';
import '../config.dart';
import '../data/content.dart';
import '../services/ask_service.dart';
import '../services/prefs.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'book_detail_screen.dart';
import 'in_app_browser.dart';

class SearchScreen extends StatelessWidget {
  const SearchScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          TabBar(
            labelColor: AppColors.sage700,
            indicatorColor: AppColors.sage600,
            tabs: [
              Tab(text: tr('اسأل المكتبة', 'Ask the Library')),
              Tab(text: tr('مواقع موثوقة', 'Trusted Sites')),
            ],
          ),
          const Expanded(
            child: TabBarView(
              children: [_AskTab(), _TrustedTab()],
            ),
          ),
        ],
      ),
    );
  }
}

class _AskTab extends StatefulWidget {
  const _AskTab();
  @override
  State<_AskTab> createState() => _AskTabState();
}

class _AskTabState extends State<_AskTab> {
  final _c = TextEditingController();
  bool _loading = false;
  AskResult? _result;
  String? _error;

  // The iPhone library has no Arabic book on the conditions of the shahada.
  final _suggestions = [
    ContentRepo.openBooksOnly
        ? ['ما هو الحديث الصحيح؟', 'What is an authentic hadith?']
        : ['ما شروط لا إله إلا الله؟', 'What are the conditions of the shahada?'],
    ['كيف أطلب العلم الشرعي؟', 'How do I begin seeking knowledge?'],
    ['ما فضل العشر من ذي الحجة؟', 'What is the virtue of the ten days of Dhul-Hijjah?'],
  ];

  /// The question goes to an outside AI service, so ask once before the first.
  Future<bool> _consent() async {
    if (Prefs.getBool('ask_ai_ok', false)) return true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('قبل أن تسأل', 'Before you ask')),
        content: Text(tr(
            'يُرسل نصّ سؤالك إلى خادمنا ثم إلى خدمة الذكاء الاصطناعي Google Gemini لصياغة الإجابة من كتب المكتبة. لا نربطه بهويتك. لا تكتب معلومات شخصية في السؤال.',
            'The text of your question is sent to our server and then to the AI service Google Gemini, which writes the answer from the library books. We do not link it to your identity. Please do not include personal information.')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text(tr('إلغاء', 'Cancel'))),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text(tr('موافق', 'Agree'))),
        ],
      ),
    );
    if (ok == true) await Prefs.setBool('ask_ai_ok', true);
    return ok == true;
  }

  Future<void> _run(String q) async {
    if (q.trim().isEmpty) return;
    if (!await _consent() || !mounted) return;
    _c.text = q;
    setState(() {
      _loading = true;
      _error = null;
      _result = null;
    });
    try {
      final r = await AskService.ask(q.trim(), AppState.I.lang);
      setState(() => _result = r);
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _openSource(AskSource s) {
    for (final b in ContentRepo.books) {
      if (b.slug == s.slug) {
        Navigator.push(context,
            MaterialPageRoute(builder: (_) => BookDetailScreen(book: b)));
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TextField(
          controller: _c,
          textInputAction: TextInputAction.search,
          onSubmitted: _run,
          decoration: InputDecoration(
            hintText: tr('اكتب سؤالك…', 'Type your question…'),
            filled: true,
            prefixIcon: const Icon(Icons.search),
            suffixIcon: IconButton(
                icon: const Icon(Icons.send), onPressed: () => _run(_c.text)),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none),
          ),
        ),
        const SizedBox(height: 8),
        Row(children: [
          const Icon(Icons.info_outline, size: 15),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              tr('إجابات استرشادية من نصوص الكتب بالذكاء الاصطناعي — ليست فتوى. (Beta)',
                  'AI-written guidance drawn from the books — not a fatwa. (Beta)'),
              style: TextStyle(
                  fontSize: 12,
                  color: softText(context, 0.6)),
            ),
          ),
        ]),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _suggestions
              .map((s) => ActionChip(
                    label: Text(tr(s[0], s[1]),
                        style: const TextStyle(fontSize: 12)),
                    onPressed: () => _run(tr(s[0], s[1])),
                  ))
              .toList(),
        ),
        const SizedBox(height: 16),
        if (_loading) const Center(child: CircularProgressIndicator()),
        if (_error != null)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text(_error!, style: const TextStyle(color: Colors.red)),
            ),
          ),
        if (_result != null) _answer(_result!),
      ],
    );
  }

  Widget _answer(AskResult r) {
    final hasAnswer = r.answer.trim().isNotEmpty;
    final hasSources = r.sources.isNotEmpty;
    // Only a true "nothing found" when the server says so, or there is neither
    // a generated answer nor any matching source pages. (The endpoint often
    // returns relevant book pages with an empty answer — show those, like the
    // website does, instead of claiming nothing was found.)
    if (r.notFound || (!hasAnswer && !hasSources)) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(tr('لم أجد إجابة في الكتب المتاحة.',
              'I did not find an answer in the available books.')),
        ),
      );
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (hasAnswer)
              Text(r.answer, style: const TextStyle(fontSize: 15, height: 1.8)),
            if (r.unavailable)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(tr(
                    'تعذّر تجهيز الإجابة الآن. أعِد المحاولة بعد قليل، أو راجع هذه الصفحات.',
                    'The answer could not be prepared right now. Try again shortly, or see these pages.')),
              ),
            if (hasSources) ...[
              if (hasAnswer) const Divider(height: 26),
              Text(
                  hasAnswer
                      ? tr('المصادر', 'Sources')
                      : tr('صفحات ذات صلة في الكتب',
                          'Relevant pages in the books'),
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              ...r.sources.map((s) => ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading:
                        const Icon(Icons.menu_book_outlined, size: 20),
                    title: Text(s.title,
                        style: const TextStyle(fontSize: 13.5)),
                    subtitle: s.page == null
                        ? null
                        : Text(tr('صفحة ${s.page}', 'page ${s.page}')),
                    onTap: () => _openSource(s),
                  )),
            ],
          ],
        ),
      ),
    );
  }
}

class _TrustedTab extends StatefulWidget {
  const _TrustedTab();
  @override
  State<_TrustedTab> createState() => _TrustedTabState();
}

class _TrustedTabState extends State<_TrustedTab> {
  final _c = TextEditingController();

  void _open(String url, String title) {
    Navigator.push(context,
        MaterialPageRoute(builder: (_) => InAppBrowser(url: url, title: title)));
  }

  void _search() {
    final q = _c.text.trim();
    if (q.isEmpty) return;
    final sites = Config.approvedSites.map((s) => 'site:$s').join(' OR ');
    final url =
        'https://www.google.com/search?q=${Uri.encodeComponent('$q ($sites)')}';
    // On iPhone the search page opens in Safari, so the app itself never shows
    // the open web (App Store age rating).
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      openUrl(context, url);
      return;
    }
    _open(url, q);
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TextField(
          controller: _c,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _search(),
          decoration: InputDecoration(
            hintText: tr('ابحث في المواقع الموثوقة…', 'Search trusted sites…'),
            filled: true,
            prefixIcon: const Icon(Icons.travel_explore),
            suffixIcon: IconButton(
                icon: const Icon(Icons.send), onPressed: _search),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none),
          ),
        ),
        const SizedBox(height: 16),
        Text(tr('المواقع المعتمدة', 'Approved sites'),
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        const SizedBox(height: 8),
        ...Config.approvedSites.map((s) => Card(
              child: ListTile(
                leading: const Icon(Icons.public, color: AppColors.sage700),
                title: Text(s),
                trailing: const Icon(Icons.chevron_right, size: 18),
                onTap: () => _open('https://$s', s),
              ),
            )),
      ],
    );
  }
}
