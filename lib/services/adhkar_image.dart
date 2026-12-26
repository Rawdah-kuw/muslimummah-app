import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../app_state.dart';
import '../models/models.dart';
import '../widgets/quran_text.dart';

/// Renders a single dhikr as a 1080×1080 shareable card (cream background,
/// matching the wird card), then opens the native share sheet. In English mode
/// the English translation is shown beneath the Arabic.
class AdhkarImage {
  static const _bg = Color(0xFFFDFBF7);
  static const _pine = Color(0xFF1B3B2B);
  static const _sage = Color(0xFF4F7263);
  static const _muted = Color(0xFF94A3B8);

  static Future<void> share(Dhikr d) async {
    final ar = AppState.I.lang == 'ar';
    final src = ar ? d.source : (d.sourceEn.isNotEmpty ? d.sourceEn : d.source);
    final note = ar ? d.note : (d.noteEn.isNotEmpty ? d.noteEn : d.note);
    final caption = [
      if (d.prefix.isNotEmpty) d.prefix,
      if (!ar && d.prefixEn.isNotEmpty) d.prefixEn,
      d.ar,
      if (!ar && d.en.isNotEmpty) d.en,
      if (src.isNotEmpty) src,
      if (note.isNotEmpty) note,
      '',
      ar ? 'أمة الإسلام' : 'Muslim Ummah',
      'www.muslimummah.app',
    ].join('\n');
    try {
      final bytes = await _render(d, ar);
      final dir = await getTemporaryDirectory();
      final f = File('${dir.path}/muslim-ummah-dhikr.png');
      await f.writeAsBytes(bytes);
      await Share.shareXFiles([XFile(f.path)],
          text: caption,
          sharePositionOrigin: const Rect.fromLTWH(0, 0, 100, 100));
    } catch (_) {
      await Share.share(caption,
          sharePositionOrigin: const Rect.fromLTWH(0, 0, 100, 100));
    }
  }

  static Future<Uint8List> _render(Dhikr d, bool ar) async {
    const s = 1080.0;
    final rec = ui.PictureRecorder();
    final c = Canvas(rec, const Rect.fromLTWH(0, 0, s, s));
    c.drawRect(const Rect.fromLTWH(0, 0, s, s), Paint()..color = _bg);
    // Frame inset well away from the edges (Instagram feed crop-safe).
    c.drawRect(
        const Rect.fromLTWH(132, 132, s - 264, s - 264),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..color = const Color(0xFFD7E4DD));

    const cx = s / 2;
    const maxW = s - 384;
    final prefix = ar ? d.prefix : (d.prefixEn.isNotEmpty ? d.prefixEn : '');
    // Several surahs in one dhikr run on, so the image keeps a readable size.
    final arText = d.ar.replaceAll('\n', ' ');
    final en =
        (!ar && d.en.isNotEmpty) ? d.en.replaceAll('\n', ' ') : '';
    final src = ar ? d.source : (d.sourceEn.isNotEmpty ? d.sourceEn : d.source);
    final note = ar ? d.note : (d.noteEn.isNotEmpty ? d.noteEn : d.note);

    // Header label.
    _draw(c, ar ? 'من الأذكار' : 'Daily Adhkar',
        cx: cx, top: 150, maxWidth: maxW, fontSize: 32,
        color: _sage, weight: FontWeight.w500, family: 'Tajawal', rtl: ar);

    // Source + benefit are measured too, so the whole block (including them) is
    // centred and never collides with the footer (fixes long adhkar overlap).
    final srcPara = src.isEmpty
        ? null
        : _para(src,
            fontSize: 28, weight: FontWeight.w600, color: _sage,
            family: 'Tajawal', rtl: ar, maxWidth: maxW, height: 1.4);
    final notePara = note.isEmpty
        ? null
        : _para(note,
            fontSize: 23, weight: FontWeight.w400, color: _muted,
            family: 'Tajawal', rtl: ar, maxWidth: maxW, height: 1.5);
    final tailH = (srcPara != null ? 40 + srcPara.height : 0) +
        (notePara != null ? 12 + notePara.height : 0);

    double arSize = 50, enSize = 30, preSize = 28;
    ui.Paragraph? prePara;
    late ui.Paragraph arPara;
    ui.Paragraph? enPara;
    for (var pass = 0; pass < 40; pass++) {
      prePara = prefix.isEmpty
          ? null
          : _para(prefix,
              fontSize: preSize, weight: FontWeight.w600, color: _sage,
              family: 'Amiri', rtl: prefix == d.prefix, maxWidth: maxW, height: 1.6);
      arPara = _para(arText,
          fontSize: arSize, weight: FontWeight.w700, color: _pine,
          family: 'Amiri', rtl: true, maxWidth: maxW, height: 1.75);
      enPara = en.isEmpty
          ? null
          : _para(en,
              fontSize: enSize, weight: FontWeight.w500,
              color: const Color(0xFF44603F), family: null, rtl: false,
              maxWidth: maxW, height: 1.4);
      final content = (prePara != null ? prePara.height + 14 : 0) +
          arPara.height +
          (enPara != null ? 20 + enPara.height : 0);
      if (content + tailH <= 540 || arSize <= 20) break;
      arSize -= enPara != null && arSize <= 30 ? 1 : 3;
      if (enSize > 22) {
        enSize -= 2;
      } else if (enSize > 16) {
        enSize -= 1; // only the longest translations need this
      }
      if (preSize > 20) preSize -= 2;
    }

    final content = (prePara != null ? prePara.height + 14 : 0) +
        arPara.height +
        (enPara != null ? 20 + enPara.height : 0);
    var y = 468 - (content + tailH) / 2;
    if (y < 214) y = 214; // stay clear of the header; there is room below
    if (prePara != null) {
      c.drawParagraph(prePara, Offset(cx - maxW / 2, y));
      y += prePara.height + 14;
    }
    c.drawParagraph(arPara, Offset(cx - maxW / 2, y));
    y += arPara.height;
    if (enPara != null) {
      y += 20;
      c.drawParagraph(enPara, Offset(cx - maxW / 2, y));
      y += enPara.height;
    }
    if (srcPara != null) {
      y += 40;
      c.drawParagraph(srcPara, Offset(cx - maxW / 2, y));
      y += srcPara.height;
    }
    if (notePara != null) {
      y += 12;
      c.drawParagraph(notePara, Offset(cx - maxW / 2, y));
      y += notePara.height;
    }

    _draw(c, ar ? 'شبكة أمة الإسلام' : 'Muslim Ummah Network',
        cx: cx, top: 858, maxWidth: s - 264, fontSize: 38,
        color: _pine, weight: FontWeight.w700, family: 'Tajawal', rtl: ar);
    _draw(c, 'muslimummah.app',
        cx: cx, top: 906, maxWidth: s - 264, fontSize: 26,
        color: _muted, weight: FontWeight.w400, family: 'Tajawal', rtl: false);

    final img = await rec.endRecording().toImage(s.toInt(), s.toInt());
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  }

  static ui.Paragraph _para(String text,
      {required double fontSize,
      required FontWeight weight,
      required Color color,
      String? family,
      required bool rtl,
      required double maxWidth,
      double height = 1.3}) {
    final pb = ui.ParagraphBuilder(ui.ParagraphStyle(
      textAlign: TextAlign.center,
      textDirection: rtl ? ui.TextDirection.rtl : ui.TextDirection.ltr,
      fontSize: fontSize,
      fontWeight: weight,
      fontFamily: family,
      height: height,
    ))
      ..pushStyle(ui.TextStyle(
          color: color,
          fontSize: fontSize,
          fontWeight: weight,
          fontFamily: family,
          height: height));
    for (final r in waqfRuns(text)) {
      if (r.waqf) {
        pb.pushStyle(ui.TextStyle(fontFamily: 'WaqfMarks'));
        pb.addText(r.text);
        pb.pop();
      } else {
        pb.addText(r.text);
      }
    }
    return pb.build()..layout(ui.ParagraphConstraints(width: maxWidth));
  }

  static double _draw(Canvas c, String text,
      {required double cx,
      required double top,
      required double maxWidth,
      required double fontSize,
      required Color color,
      FontWeight weight = FontWeight.w400,
      String? family,
      required bool rtl}) {
    final p = _para(text,
        fontSize: fontSize, weight: weight, color: color, family: family,
        rtl: rtl, maxWidth: maxWidth);
    c.drawParagraph(p, Offset(cx - maxWidth / 2, top));
    return p.height;
  }
}
