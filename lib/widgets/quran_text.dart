import 'package:flutter/painting.dart';

final _waqf = RegExp('[\u00a0 ][\u06d6-\u06db]');

/// Splits Arabic text so the pause (waqf) signs use the WaqfMarks font.
/// Amiri lifts them so high that they land on the line above.
List<({String text, bool waqf})> waqfRuns(String text) {
  final out = <({String text, bool waqf})>[];
  var i = 0;
  for (final m in _waqf.allMatches(text)) {
    if (m.start > i) out.add((text: text.substring(i, m.start), waqf: false));
    out.add((text: '\u00a0${m[0]!.substring(1)}', waqf: true));
    i = m.end;
  }
  if (i < text.length) out.add((text: text.substring(i), waqf: false));
  return out;
}

TextSpan quranSpan(String text, TextStyle style) => TextSpan(
      style: style,
      children: [
        for (final r in waqfRuns(text))
          TextSpan(
              text: r.text,
              style: r.waqf ? const TextStyle(fontFamily: 'WaqfMarks') : null),
      ],
    );
