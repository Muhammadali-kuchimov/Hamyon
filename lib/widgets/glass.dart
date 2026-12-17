import 'dart:ui';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../data/models.dart';

/// Apple "Liquid Glass" uslubidagi yarim shaffof sirt.
///
/// [blur] yoqilsa orqadagi narsa xiralashtiriladi (tab bar, sheet kabi suzuvchi
/// elementlar uchun). Ro'yxat kartalarida blur o'chiq — fon o'zi yumshoq
/// gradient bo'lgani uchun shaffoflik yetarli va Android'da tezroq ishlaydi.
class Glass extends StatelessWidget {
  final Widget child;
  final BorderRadius radius;
  final bool blur;
  final Color? tint;
  final bool shadow;
  final EdgeInsetsGeometry? padding;
  final double strength;

  const Glass({
    super.key,
    required this.child,
    this.radius = const BorderRadius.all(Radius.circular(22)),
    this.blur = false,
    this.tint,
    this.shadow = true,
    this.padding,
    this.strength = 1,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final t = tint;
    // Yuqoridan pastga yorug'lik tushgandek: tepasi biroz yorqinroq.
    final fill = t != null
        ? [t.withValues(alpha: 0.92), t.withValues(alpha: 0.78)]
        : dark
            ? [Colors.white.withValues(alpha: 0.13 * strength), Colors.white.withValues(alpha: 0.06 * strength)]
            : [Colors.white.withValues(alpha: 0.82), Colors.white.withValues(alpha: 0.58)];
    final edge = dark ? Colors.white.withValues(alpha: 0.16) : Colors.white.withValues(alpha: 0.95);

    Widget body = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: fill),
      ),
      child: CustomPaint(
        foregroundPainter: _RimPainter(radius: radius, dark: dark, tinted: t != null, edge: edge),
        child: padding == null ? child : Padding(padding: padding!, child: child),
      ),
    );
    if (blur) {
      body = BackdropFilter(filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28), child: body);
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: shadow
            ? [
                BoxShadow(
                  color: (t ?? Colors.black).withValues(alpha: t != null ? 0.30 : (dark ? 0.35 : 0.07)),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ]
            : null,
      ),
      child: ClipRRect(borderRadius: radius, child: body),
    );
  }
}

/// Shishaning chetidagi yaltiroq hoshiya (specular rim): tepada yorqin, pastda so'nadi.
class _RimPainter extends CustomPainter {
  final BorderRadius radius;
  final bool dark;
  final bool tinted;
  final Color edge;
  _RimPainter({required this.radius, required this.dark, required this.tinted, required this.edge});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rr = radius.toRRect(rect).deflate(0.5);
    final top = tinted ? Colors.white.withValues(alpha: 0.55) : edge;
    final bottom = tinted ? Colors.white.withValues(alpha: 0.10) : edge.withValues(alpha: dark ? 0.03 : 0.25);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [top, bottom, top.withValues(alpha: top.a * 0.5)],
        stops: const [0, 0.6, 1],
      ).createShader(rect);
    canvas.drawRRect(rr, paint);
  }

  @override
  bool shouldRepaint(_RimPainter old) => old.dark != dark || old.tinted != tinted || old.radius != radius;
}

/// Butun sahifa orqasidagi yumshoq rangli fon — shisha effekti shu fonda ko'rinadi.
class AppBackdrop extends StatelessWidget {
  final Widget child;
  const AppBackdrop({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final base = dark ? const Color(0xFF05060A) : const Color(0xFFEFF1F7);
    Widget blob(Alignment a, double size, Color c, double alpha) => Align(
          alignment: a,
          child: FractionalTranslation(
            translation: Offset(a.x * 0.35, a.y * 0.25),
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [c.withValues(alpha: alpha), c.withValues(alpha: 0)]),
              ),
            ),
          ),
        );
    return ColoredBox(
      color: base,
      child: Stack(fit: StackFit.expand, children: [
        IgnorePointer(
          child: Stack(fit: StackFit.expand, children: [
            blob(const Alignment(-1, -1), 520, const Color(0xFF3B82F6), dark ? 0.38 : 0.30),
            blob(const Alignment(1.1, -0.35), 460, const Color(0xFFA855F7), dark ? 0.30 : 0.22),
            blob(const Alignment(-1, 0.55), 420, const Color(0xFF2DD4BF), dark ? 0.22 : 0.20),
            blob(const Alignment(1, 1), 520, const Color(0xFFF472B6), dark ? 0.22 : 0.18),
          ]),
        ),
        child,
      ]),
    );
  }
}

/// Har bir sahifani rangli fon bilan o'rab, iOS o'tish animatsiyasini beradi.
class GlassPageTransitionsBuilder extends PageTransitionsBuilder {
  const GlassPageTransitionsBuilder();
  static const _cupertino = CupertinoPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context, Animation<double> animation,
          Animation<double> secondaryAnimation, Widget child) =>
      _cupertino.buildTransitions(route, context, animation, secondaryAnimation, AppBackdrop(child: child));
}

/// Standart toifalar uchun SF Symbols uslubidagi ikonkalar.
const Map<String, IconData> categoryIcons = {
  'food': CupertinoIcons.cart_fill,
  'transport': CupertinoIcons.car_fill,
  'home': CupertinoIcons.house_fill,
  'phone': CupertinoIcons.phone_fill,
  'shopping': CupertinoIcons.bag_fill,
  'health': CupertinoIcons.heart_fill,
  'education': CupertinoIcons.book_fill,
  'fun': CupertinoIcons.film_fill,
  'credit': CupertinoIcons.creditcard_fill,
  'other': CupertinoIcons.square_grid_2x2_fill,
  'salary': CupertinoIcons.briefcase_fill,
  'business': CupertinoIcons.chart_bar_alt_fill,
  'gift': CupertinoIcons.gift_fill,
  'other_income': CupertinoIcons.money_dollar_circle_fill,
};

/// Toifa belgisi: rangli "squircle" ichida oq ikonka (iOS uslubi).
/// Foydalanuvchi o'zi yaratgan toifalarda tanlangan emoji ko'rsatiladi.
class CategoryIcon extends StatelessWidget {
  final TxnCategory category;
  final double size;
  const CategoryIcon(this.category, {super.key, this.size = 42});

  @override
  Widget build(BuildContext context) {
    final c = Color(category.tone);
    final icon = categoryIcons[category.id];
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.28),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.lerp(c, Colors.white, 0.18)!, c],
        ),
        boxShadow: [BoxShadow(color: c.withValues(alpha: 0.30), blurRadius: 8, offset: const Offset(0, 3))],
      ),
      child: icon != null
          ? Icon(icon, color: Colors.white, size: size * 0.5)
          : Text(category.emoji, style: TextStyle(fontSize: size * 0.5)),
    );
  }
}
