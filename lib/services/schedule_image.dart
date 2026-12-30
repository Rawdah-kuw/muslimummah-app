import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../config.dart';
import '../models/models.dart';
import 'rawdah_service.dart';

/// Renders a day's Rawdah schedule as one or more 1080×1920 images, laid out
/// like the website's (components/Rawdah.jsx). Every image must keep the exact
/// 9:16 story size: Instagram zooms any other shape in to fill the screen.
class ScheduleImage {
  static const _w = 1080.0;
  static const _h = 1920.0;
  static const _start = 376.0; // first card, below the header and hadith
  static const _maxY = _h - 170; // last card ends above the footer
  static const _cardX = 60.0;
  static const _cardW = _w - 2 * _cardX;
  static const _rightW = _cardW * 0.51; // title + teacher
  static const _leftW = _cardW * 0.39; // badges + time/place + contact

  static const _pine = Color(0xFF1B3B2B);
  static const _cream = Color(0xFFFDFBF7);

  static Future<void> share(String day, List<Lesson> lessons) async {
    final caption =
        'جدول دروس $day — روضة · أمة الإسلام\nجميع الأوقات بتوقيت الكويت (GMT+3)\n\n$kRawdahInvite';
    const origin = Rect.fromLTWH(0, 0, 100, 100);
    try {
      if (lessons.isEmpty) {
        await Share.share(caption, sharePositionOrigin: origin);
        return;
      }
      final images = await render(day, lessons);
      final dir = await getTemporaryDirectory();
      final files = <XFile>[];
      for (var p = 0; p < images.length; p++) {
        final f = File('${dir.path}/rawdah-schedule-${p + 1}.png');
        await f.writeAsBytes(images[p]);
        files.add(XFile(f.path));
      }
      await Share.shareXFiles(files,
          text: caption, sharePositionOrigin: origin);
    } catch (_) {
      await Share.share(caption, sharePositionOrigin: origin);
    }
  }

  /// One PNG per page; a page takes as many lessons as fit above the footer.
  static Future<List<Uint8List>> render(
      String day, List<Lesson> lessons) async {
    final pages = <List<Lesson>>[];
    var cur = <Lesson>[];
    var y = _start;
    for (final l in lessons) {
      final h = _rowHeight(l);
      if (y + h > _maxY && cur.isNotEmpty) {
        pages.add(cur);
        cur = [];
        y = _start;
      }
      cur.add(l);
      y += h;
    }
    if (cur.isNotEmpty) pages.add(cur);

    final date = _dateLabel(day, lessons);
    final out = <Uint8List>[];
    for (var p = 0; p < pages.length; p++) {
      final rec = ui.PictureRecorder();
      final c = Canvas(rec, const Rect.fromLTWH(0, 0, _w, _h));
      _header(c, day, date);
      var top = _start;
      for (final l in pages[p]) {
        final h = _rowHeight(l);
        _row(c, l, top, h - 16);
        top += h;
      }
      _footer(c, p + 1, pages.length);
      final img = await rec.endRecording().toImage(_w.toInt(), _h.toInt());
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      out.add(data!.buffer.asUint8List());
    }
    return out;
  }

  static const _months = [
    'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', //
    'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
  ];

  /// The day's date: a dated lesson's own date, else the next such weekday.
  static String _dateLabel(String day, List<Lesson> lessons) {
    DateTime? d;
    for (final l in lessons) {
      if (l.lessonDate != null && l.day == day && !l.isRecurring) {
        d = DateTime.tryParse(l.lessonDate!);
        if (d != null) break;
      }
    }
    if (d == null) {
      final i = RawdahService.days.indexOf(day);
      if (i < 0) return '';
      final now = DateTime.now().toUtc().add(const Duration(hours: 3));
      d = DateTime.utc(now.year, now.month, now.day)
          .add(Duration(days: (i - now.weekday % 7 + 7) % 7));
    }
    final g = '${d.day} ${_months[d.month - 1]}';
    final h = hijriLabel(d);
    return h.isEmpty ? g : '$g · $h';
  }

  static const _hijriMonths = [
    'محرم', 'صفر', 'ربيع الأول', 'ربيع الآخر', 'جمادى الأولى', //
    'جمادى الآخرة', 'رجب', 'شعبان', 'رمضان', 'شوال', 'ذو القعدة', 'ذو الحجة',
  ];

  /// Umm al-Qura month lengths from 1 Rajab 1448 (10 December 2026) to the end
  /// of 2036, taken from the calendar data the website uses: 0 = 29, 1 = 30 days.
  static const _hijriLengths =
      '110101001010110110101001010110111001001101101100100101101101'
      '0100101011011010100101101011010010101011101001001011110100100101';

  /// Day and month in the Umm al-Qura calendar, or '' outside the table.
  static String hijriLabel(DateTime d) {
    var days = DateTime.utc(d.year, d.month, d.day)
        .difference(DateTime.utc(2026, 12, 10))
        .inDays;
    if (days < 0) return '';
    for (var i = 0; i < _hijriLengths.length; i++) {
      final len = _hijriLengths[i] == '1' ? 30 : 29;
      if (days < len) return '${days + 1} ${_hijriMonths[(6 + i) % 12]}';
      days -= len;
    }
    return '';
  }

  static void _header(Canvas c, String day, String date) {
    c.drawRect(const Rect.fromLTWH(0, 0, _w, _h), Paint()..color = _cream);
    c.drawRect(const Rect.fromLTWH(0, 0, _w, 188), Paint()..color = _pine);
    _center(c, 'روضة · مجالس ودروس الذكر', 54, 28, const Color(0xFFA8C3B4),
        FontWeight.w500);
    _center(c, day, 114, 50, _cream, FontWeight.w700);
    _center(c, date, 158, 30, const Color(0xFFC9DCD0), FontWeight.w500);

    // "رياض الجنة" hadith header (Amiri so the ﷺ ligature renders).
    _center(c, 'قال رسول الله ﷺ:', 230, 26, const Color(0xFF6F8D7F),
        FontWeight.w700,
        family: 'Amiri');
    _center(c, '«إذا مَرَرْتُم برياضِ الجنةِ فارْتَعُوا»', 278, 33, _pine,
        FontWeight.w700,
        family: 'Amiri');
    _center(c, 'قيل: وما رياضُ الجنة؟ قال: «حِلَقُ الذِّكْر» — رواه الترمذي',
        318, 24, const Color(0xFF6F8D7F), FontWeight.w500);
    c.drawRect(const Rect.fromLTWH(150, 347, _w - 300, 2),
        Paint()..color = const Color(0xFFE4DBD3));
  }

  static void _footer(Canvas c, int page, int total) {
    const grey = Color(0xFF94A3B8);
    if (total > 1) {
      _center(c, '$page / $total', _h - 134, 24, grey, FontWeight.w400,
          rtl: false);
    }
    _center(c, 'جميع الأوقات بتوقيت الكويت (GMT+3)', _h - 96, 26, grey,
        FontWeight.w400);
    _center(c, 'شبكة أمة الإسلام · muslimummah.app', _h - 50, 32, _pine,
        FontWeight.w700);
  }

  // ── Lesson card: title and teacher on the right; audience, time, place and
  //    contact on the left ─────────────────────────────────────────
  static ui.Paragraph _title(Lesson l) => _para(l.title,
      size: 34,
      color: _pine,
      weight: FontWeight.w700,
      width: _rightW,
      align: TextAlign.right,
      maxLines: 2,
      family: 'Amiri',
      height: 40 / 34);

  static ui.Paragraph _info(Lesson l) => _para(
      [l.time, l.area, l.location].where((s) => s.isNotEmpty).join('  ·  '),
      size: 25,
      color: const Color(0xFF475569),
      weight: FontWeight.w400,
      width: _leftW,
      align: TextAlign.left,
      maxLines: 2,
      height: 30 / 25);

  static String _contact(Lesson l) => [
        if (l.instagram.isNotEmpty)
          l.instagram.startsWith('@') ? l.instagram : '@${l.instagram}',
        if (l.phone.isNotEmpty) l.phone,
      ].join(' · ');

  static bool _hasInfo(Lesson l) =>
      l.time.isNotEmpty || l.area.isNotEmpty || l.location.isNotEmpty;

  static double _rowHeight(Lesson l) {
    final right = _title(l).height + (l.teacher.isNotEmpty ? 32.0 : 0.0);
    final left = 34.0 +
        (_hasInfo(l) ? _info(l).height : 0.0) +
        (_contact(l).isNotEmpty ? 28.0 : 0.0);
    return 64 + (right > left ? right : left);
  }

  static void _row(Canvas c, Lesson l, double top, double slot) {
    final women = RawdahService.genderOf(l) == 'نساء';
    final accent = women ? const Color(0xFFB58D88) : const Color(0xFF5A7A8A);
    final tint = women ? const Color(0xFFFBF1F3) : const Color(0xFFEEF4FA);
    void box(double x, double y, double w, double h, double r, Color color) =>
        c.drawRRect(
            RRect.fromRectAndRadius(
                Rect.fromLTWH(x, y, w, h), Radius.circular(r)),
            Paint()..color = color);
    box(_cardX, top, _cardW, slot, 22, tint);
    box(_cardX + _cardW - 12, top + 12, 7, slot - 24, 4, accent);

    // Left column
    const xL = _cardX + 34;
    var px = xL;
    void badge(String t, Color bg, Color fg) {
      final p = _para(t,
          size: 21,
          color: fg,
          weight: FontWeight.w700,
          width: _leftW,
          align: TextAlign.left);
      final w = p.maxIntrinsicWidth + 26;
      if (px + w > xL + _leftW + 20) return;
      box(px, top + 16, w, 32, 16, bg);
      c.drawParagraph(p, Offset(px + 13, top + 16 + (32 - p.height) / 2));
      px += w + 8;
    }

    badge(women ? 'للنساء' : 'للجميع', accent, Colors.white);
    for (final t in l.types) {
      final online = t == 'اونلاين';
      badge(t, online ? const Color(0xFFDBE7F0) : const Color(0xFFE2ECE7),
          online ? const Color(0xFF3F5F70) : const Color(0xFF3E5A4E));
    }
    var ly = top + 52;
    if (_hasInfo(l)) {
      final p = _info(l);
      c.drawParagraph(p, Offset(xL, ly));
      ly += p.height;
    }
    final contact = _contact(l);
    if (contact.isNotEmpty) {
      c.drawParagraph(
          _para(contact,
              size: 23,
              color: const Color(0xFF7C8CA1),
              weight: FontWeight.w400,
              width: _leftW,
              align: TextAlign.left,
              rtl: false), // keeps the @ in front of the account name
          Offset(xL, ly));
    }

    // Right column
    const xR = _cardX + _cardW - 34 - _rightW;
    final title = _title(l);
    // Same baselines as the website.
    c.drawParagraph(title, Offset(xR, top + 72 - title.alphabeticBaseline));
    if (l.teacher.isNotEmpty) {
      final teacher = _para('مع ${l.teacher}',
          size: 26,
          color: const Color(0xFF4F7263),
          weight: FontWeight.w700,
          width: _rightW,
          align: TextAlign.right);
      c.drawParagraph(
          teacher,
          Offset(xR,
              top + 40 + title.height + 26 - teacher.alphabeticBaseline));
    }
  }

  // ── Text helpers ────────────────────────────────────────────────
  static void _center(Canvas c, String text, double baseline, double size,
      Color color, FontWeight weight,
      {String family = 'Tajawal', bool rtl = true}) {
    if (text.isEmpty) return;
    final p = _para(text,
        size: size,
        color: color,
        weight: weight,
        width: _w - 120,
        align: TextAlign.center,
        family: family,
        rtl: rtl);
    c.drawParagraph(p, Offset(60, baseline - p.alphabeticBaseline));
  }

  static ui.Paragraph _para(String text,
      {required double size,
      required Color color,
      required FontWeight weight,
      required double width,
      required TextAlign align,
      int maxLines = 1,
      String family = 'Tajawal',
      double? height,
      bool rtl = true}) {
    final pb = ui.ParagraphBuilder(ui.ParagraphStyle(
      textAlign: align,
      textDirection: rtl ? ui.TextDirection.rtl : ui.TextDirection.ltr,
      fontSize: size,
      fontWeight: weight,
      fontFamily: family,
      maxLines: maxLines,
      height: height,
      ellipsis: '…',
    ))
      ..pushStyle(ui.TextStyle(
          color: color,
          fontSize: size,
          fontWeight: weight,
          fontFamily: family,
          height: height))
      ..addText(text);
    return pb.build()..layout(ui.ParagraphConstraints(width: width));
  }
}
