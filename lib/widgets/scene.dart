import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme.dart';

/// A gradient "scene" palette for a card. [dark] = dark background (light text).
class CardScene {
  final List<Color> colors;
  final bool dark;
  const CardScene(this.colors, this.dark);

  Color get onColor => dark ? AppColors.pearl50 : AppColors.pine900;
  // Solid, for the same reason as softText.
  Color get subColor => Color.lerp(Color.lerp(colors.first, colors.last, 0.5),
      dark ? AppColors.pearl50 : AppColors.pine800, dark ? 0.82 : 0.75)!;
  Color get ringColor => dark
      ? AppColors.pearl50.withValues(alpha: 0.11)
      : AppColors.pine800.withValues(alpha: 0.07);
}

/// Curated on-brand gradients (pine/pearl/sage family with warm/cool accents).
class Scenes {
  static const pine = CardScene([Color(0xFF1B3B2B), Color(0xFF2E5442)], true);
  static const sage = CardScene([Color(0xFF4F7263), Color(0xFF77A08D)], true);
  // Foundation set — a graduated green scale: Library (darkest) → Curriculum
  // (mid) → Rawdah (lightest, dark text). One colour family, ordered depth.
  static const libCard = CardScene([Color(0xFF1B3B2B), Color(0xFF10271C)], true);
  static const curCard = CardScene([Color(0xFF54786A), Color(0xFF3E5A4E)], true);
  static const rawdahCard =
      CardScene([Color(0xFFD3E3D9), Color(0xFFB4CDBD)], false);
  // Beacons — palest sage, one step lighter than Rawdah (keeps the graduated
  // green family instead of the old clay/brown), with dark text.
  static const beacons =
      CardScene([Color(0xFFEDF5F0), Color(0xFFDBE9E1)], false);
  // Maghrib sunset — warm amber into dusky plum.
  static const dusk = CardScene([Color(0xFFCB6E45), Color(0xFF5A3A58)], true);
  static const night = CardScene([Color(0xFF223452), Color(0xFF14251E)], true);
  // Fajr dawn — soft first-light blue into warm peach.
  static const dawn = CardScene([Color(0xFFAFC6E6), Color(0xFFF3E0C7)], false);
  static const sky = CardScene([Color(0xFFBFD8EC), Color(0xFFEDF3F0)], false);
  static const pearl = CardScene([Color(0xFFF7F4ED), Color(0xFFE7E4D8)], false);

  // Adhkar cards: morning = light sky blue (dark text); evening = deep,
  // muted indigo/slate (calm, not vivid).
  static const morningSky =
      CardScene([Color(0xFFBFE0F2), Color(0xFFE9F3F8)], false);
  static const eveningIndigo =
      CardScene([Color(0xFF333E63), Color(0xFF1B2138)], true);

  // Tools grid — one cohesive muted "earthy garden" family.
  static const toolTeal = CardScene([Color(0xFF4F6E68), Color(0xFF6B8A84)], true);
  static const toolSage = CardScene([Color(0xFF3E5A4E), Color(0xFF557264)], true);
  static const toolSlate = CardScene([Color(0xFF5A6A82), Color(0xFF74869C)], true);
  static const toolClay = CardScene([Color(0xFFB08968), Color(0xFFC7A488)], false);
  static const toolSand = CardScene([Color(0xFFC7B299), Color(0xFFDDCCB6)], false);
  static const toolMoss = CardScene([Color(0xFF9CAF88), Color(0xFFBCC9A8)], false);

  // Quote of the Day — dark green of the app-logo background (#16302A).
  static const quote = CardScene([Color(0xFF16302A), Color(0xFF0F241F)], true);

  // Curriculum palette — muted, cohesive "earthy garden" set (Option B).
  static const curriculum = [
    CardScene([Color(0xFF2E4A3C), Color(0xFF3E5A4E)], true),
    CardScene([Color(0xFF3E5A4E), Color(0xFF557264)], true),
    CardScene([Color(0xFF4F6E68), Color(0xFF6B8A84)], true),
    CardScene([Color(0xFF6E7F55), Color(0xFF8A9A6B)], true),
    CardScene([Color(0xFF8296A8), Color(0xFF9FB1C0)], true),
    CardScene([Color(0xFF7A6E86), Color(0xFF948AA0)], true),
    CardScene([Color(0xFFB08968), Color(0xFFC7A488)], false),
    CardScene([Color(0xFFC7B299), Color(0xFFDDCCB6)], false),
    CardScene([Color(0xFF9CAF88), Color(0xFFBCC9A8)], false),
  ];
}

/// Paints the brand mark as a soft watermark: an open ring with a glossy pearl.
class _PearlPainter extends CustomPainter {
  final CardScene scene;
  final bool rtl;
  _PearlPainter(this.scene, {this.rtl = true});

  @override
  void paint(Canvas canvas, Size size) {
    final dark = scene.dark;
    // Sit on the side opposite the text so it never overlaps it: text is
    // start-aligned (right in RTL → pearl left; left in LTR → pearl right).
    final r = math.min(size.height * 0.34, size.width * 0.16);
    final cx = rtl ? r * 0.85 : size.width - r * 0.85;
    final center = Offset(cx, size.height * 0.5);

    // Open ring ("C" of the logo); its left side clips off the edge.
    final arcPaint = Paint()
      ..color = scene.ringColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.16
      ..strokeCap = StrokeCap.round;
    const gapHalf = 0.55;
    canvas.drawArc(Rect.fromCircle(center: center, radius: r), gapHalf,
        (2 * math.pi) - (2 * gapHalf), false, arcPaint);

    // Glossy pearl at the centre (smaller, softer).
    final pr = r * 0.5;
    final orbRect = Rect.fromCircle(center: center, radius: pr);
    final centre = Colors.white.withValues(alpha: dark ? 0.40 : 0.60);
    final mid = dark
        ? AppColors.pearl50.withValues(alpha: 0.12)
        : AppColors.sage500.withValues(alpha: 0.15);
    final edge =
        (dark ? AppColors.pearl50 : AppColors.pine800).withValues(alpha: 0.0);
    final orbShader = RadialGradient(
      center: const Alignment(-0.4, -0.4),
      radius: 0.95,
      colors: [centre, mid, edge],
      stops: const [0.0, 0.5, 1.0],
    ).createShader(orbRect);
    canvas.drawCircle(center, pr, Paint()..shader = orbShader);
  }

  @override
  bool shouldRepaint(covariant _PearlPainter old) =>
      old.scene != scene || old.rtl != rtl;
}

/// The pearl motif as a fill-able backdrop (use inside a Stack / Positioned.fill).
class PearlBackdrop extends StatelessWidget {
  final CardScene scene;
  const PearlBackdrop(this.scene, {super.key});
  @override
  Widget build(BuildContext context) => CustomPaint(
      painter: _PearlPainter(scene,
          rtl: Directionality.of(context) == TextDirection.rtl),
      size: Size.infinite);
}

/// A compact, tappable gradient card for a main section (text + pearl motif).
class SceneCard extends StatelessWidget {
  final CardScene scene;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final double height;
  const SceneCard({
    super.key,
    required this.scene,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.height = 100,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: scene.colors,
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
              color: scene.colors.last.withValues(alpha: 0.24),
              blurRadius: 12,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            Positioned.fill(
                child: CustomPaint(
                    painter: _PearlPainter(scene,
                        rtl: Directionality.of(context) == TextDirection.rtl))),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(title,
                      style: TextStyle(
                          color: scene.onColor,
                          fontSize: 19,
                          fontWeight: FontWeight.w800)),
                  const SizedBox(height: 3),
                  Text(subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          TextStyle(color: scene.subColor, fontSize: 12.5)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A smaller square tool tile — pearl motif + label, no icon.
class ToolTile extends StatelessWidget {
  final CardScene scene;
  final String title;
  final VoidCallback onTap;
  const ToolTile({
    super.key,
    required this.scene,
    required this.title,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: scene.colors,
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          borderRadius: BorderRadius.circular(18),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            Positioned.fill(
                child: CustomPaint(
                    painter: _PearlPainter(scene,
                        rtl: Directionality.of(context) == TextDirection.rtl))),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Align(
                alignment: AlignmentDirectional.bottomStart,
                child: Text(title,
                    style: TextStyle(
                        color: scene.onColor,
                        fontSize: 14,
                        fontWeight: FontWeight.w700)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
