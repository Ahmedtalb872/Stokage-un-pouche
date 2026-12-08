import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../theme/app_colors.dart';

/// شعار المؤسسة بهوية CODEVIE: مربع كحلي مستدير الزوايا فيه حرف «ف» ذهبي،
/// بجانب اسم المؤسسة.
///
/// الكلمة الأولى من اسم المؤسسة تُكتب كبيرة، وبقية الاسم تحتها عند [showRest]،
/// فيتغير الشعار تلقائياً إذا غُيّر الاسم من الإعدادات.
class BrandLogo extends StatelessWidget {
  /// على خلفية داكنة (القائمة الجانبية) يكون الاسم ذهبياً.
  final bool onDark;
  final double size;
  final bool showRest;

  /// اسم المؤسسة؛ إن لم يُمرَّر يؤخذ من بيانات التطبيق.
  final String? name;
  const BrandLogo({
    super.key,
    this.onDark = false,
    this.size = 40,
    this.showRest = true,
    this.name,
  });

  @override
  Widget build(BuildContext context) {
    final name =
        (this.name ?? context.select<AppState, String>((s) => s.company.name))
            .trim();
    final space = name.indexOf(' ');
    final first = space < 0 ? name : name.substring(0, space);
    final rest = space < 0 || !showRest ? '' : name.substring(space + 1);
    final color = onDark ? AppColors.navAccent : AppColors.brand;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        BrandMark(size: size * 1.2, onDark: onDark),
        SizedBox(width: size * 0.25),
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              first,
              style: TextStyle(
                color: color,
                fontSize: size,
                fontWeight: FontWeight.w900,
                height: 1.2,
              ),
            ),
            if (rest.isNotEmpty) ...[
              SizedBox(height: size * 0.12),
              Text(
                rest,
                style: TextStyle(
                  color: onDark ? Colors.white : AppColors.muted,
                  fontSize: size * 0.4,
                  fontWeight: FontWeight.bold,
                  height: 1.0,
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

/// رمز «الفخامة»: مربع كحلي مستدير بحرف «ف» ذهبي وخط ذهبي رفيع أسفله.
class BrandMark extends StatelessWidget {
  final double size;

  /// على خلفية كحلية يُحاط الرمز بإطار ذهبي ليظهر.
  final bool onDark;
  const BrandMark({super.key, required this.size, this.onDark = false});

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: AppColors.brand,
      borderRadius: BorderRadius.circular(size * 0.24),
      border: onDark
          ? Border.all(color: AppColors.gold, width: size * 0.03)
          : null,
      boxShadow: onDark
          ? null
          : const [
              BoxShadow(
                color: Color(0x330B1F3A),
                blurRadius: 8,
                offset: Offset(0, 3),
              ),
            ],
    ),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          'ف',
          style: TextStyle(
            color: AppColors.gold,
            fontSize: size * 0.56,
            fontWeight: FontWeight.w900,
            height: 1.0,
          ),
        ),
        SizedBox(height: size * 0.04),
        Container(
          width: size * 0.36,
          height: size * 0.045,
          decoration: BoxDecoration(
            color: AppColors.gold,
            borderRadius: BorderRadius.circular(size),
          ),
        ),
      ],
    ),
  );
}

/// خلفية لافتة الصفحة بهوية CODEVIE: لوح كحلي بتدرج خفيف، عليه شبكة نقاط
/// ذهبية باهتة وأقواس ذهبية، وفي طرفه رمز «ف» كبير.
class BannerArt extends StatelessWidget {
  final double width;
  const BannerArt({super.key, this.width = 420});

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(
            painter: _PatternPainter(
              mirror: Directionality.of(context) == TextDirection.ltr,
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 28),
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              child: LayoutBuilder(
                builder: (context, box) => BrandMark(
                  size: (box.maxHeight * 0.55).clamp(48.0, 120.0),
                  onDark: true,
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _PatternPainter extends CustomPainter {
  final bool mirror;
  const _PatternPainter({required this.mirror});

  @override
  void paint(Canvas canvas, Size size) {
    if (mirror) {
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }
    final w = size.width, h = size.height;
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF13294D), AppColors.brand],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ).createShader(rect),
    );

    // شبكة نقاط ذهبية باهتة.
    final dot = Paint()..color = AppColors.gold.withValues(alpha: 0.14);
    const step = 18.0;
    for (var y = step / 2; y < h; y += step) {
      for (var x = step / 2; x < w; x += step) {
        canvas.drawCircle(Offset(x, y), 1.4, dot);
      }
    }

    // أقواس ذهبية متحدة المركز في الجهة اليسرى (نهاية السطر بالعربية).
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final center = Offset(w * 0.08, h * 1.05);
    for (var i = 0; i < 4; i++) {
      arc.color = AppColors.gold.withValues(alpha: 0.5 - i * 0.1);
      canvas.drawCircle(center, h * (0.45 + i * 0.22), arc);
    }

    // شريط ذهبي رفيع أسفل اللوح.
    canvas.drawRect(
      Rect.fromLTWH(0, h - 4, w, 4),
      Paint()..color = AppColors.gold,
    );
  }

  @override
  bool shouldRepaint(_PatternPainter old) => old.mirror != mirror;
}
