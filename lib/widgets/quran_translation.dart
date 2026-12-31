import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data/quran_index.dart';
import '../theme.dart';
import 'common.dart';

const _version = '1.1.3';

/// The English meanings of the ayahs on one mushaf page. The publisher's terms
/// forbid changing the text: show it whole, footnotes included.
class QuranTranslation extends StatelessWidget {
  final int page;
  const QuranTranslation({super.key, required this.page});

  static Future<List>? _all; // read once, shared by all pages
  static Future<List> load() => _all ??= rootBundle
      .loadString('assets/data/quran_en_hilali_khan.json')
      .then((s) => jsonDecode(s) as List);

  @override
  Widget build(BuildContext context) {
    final soft = softText(context, 0.65);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final accent = dark ? AppColors.sage300 : AppColors.sage700;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: FutureBuilder<List>(
        future: load(),
        builder: (context, snap) {
          if (snap.hasError) {
            return const Center(
                child: Text('The translation could not be opened.'));
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final ayahs = snap.data![page - 1] as List;
          return SelectionArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
              children: [
                const Text("Translation of the meanings of the Noble Qur'an",
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(
                    'Translated by Muhammad Taqi-ud-Din al-Hilali and Muhammad Muhsin Khan',
                    style: TextStyle(fontSize: 12.5, color: soft)),
                const SizedBox(height: 8),
                for (final a in ayahs) ..._ayah(context, a as List, accent),
                const SizedBox(height: 14),
                Text(
                    'A translation conveys the meanings and is not the Quran itself. Text shown without changes. Source: QuranEnc.com, version $_version',
                    style: TextStyle(fontSize: 12, height: 1.5, color: soft)),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    style: TextButton.styleFrom(padding: EdgeInsets.zero),
                    onPressed: () => openUrl(context,
                        'https://quranenc.com/en/browse/english_hilali_khan'),
                    child: const Text('Open QuranEnc.com'),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  List<Widget> _ayah(BuildContext context, List a, Color accent) {
    final surah = a[0] as int, n = a[1] as int;
    final notes = (a.length > 3 ? a[3] ?? '' : '').toString();
    return [
      if (n == 1)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Text('$surah. ${QuranIndex.surahs[surah - 1].en}',
              textAlign: TextAlign.center,
              style:
                  const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        ),
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            width: 52,
            child: Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text('$surah:$n',
                  style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: accent)),
            ),
          ),
          Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(a[2] as String,
                      style: const TextStyle(fontSize: 16, height: 1.55)),
                  if (notes.isNotEmpty) _Notes(notes, accent),
                ]),
          ),
        ]),
      ),
      const Divider(height: 1),
    ];
  }
}

class _Notes extends StatefulWidget {
  final String text;
  final Color accent;
  const _Notes(this.text, this.accent);
  @override
  State<_Notes> createState() => _NotesState();
}

class _NotesState extends State<_Notes> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      TextButton.icon(
        style: TextButton.styleFrom(
            padding: EdgeInsets.zero, foregroundColor: widget.accent),
        onPressed: () => setState(() => _open = !_open),
        icon: Icon(_open ? Icons.expand_less : Icons.expand_more, size: 18),
        label: const Text('Footnotes', style: TextStyle(fontSize: 13)),
      ),
      if (_open)
        Text(widget.text, style: const TextStyle(fontSize: 14, height: 1.55)),
    ]);
  }
}
