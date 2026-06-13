import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppColors {
  static const primary = Color(0xFF4A7068); // أخضر مزرق غامق (sage/teal)
  static const primaryDark = Color(0xFF385850); // أغمق - تدرّجات وظلال
  static const primaryLight = Color(0xFF6F9D92); // أفتح - لمسات وخلفيات
  static const onBrand = Colors.white; // النص/الأيقونات فوق الأساسي
  static const accent = Color(0xFFCBA36A); // ذهبي ناعم - لمسات مميزة
  static const surface = Color(0xFFEDF2F0); // off-white مزرق - خلفية التطبيق
  static const card = Colors.white;
  static const textPrimary = Color(0xFF1E2E2A); // teal-charcoal غامق
  static const textSecondary = Color(0xFF6A7C78); // teal-grey
  static const success = Color(0xFF2E9E83);
  static const warning = Color(0xFFE0A458);
  static const danger = Color(0xFFD96B6B);
  static const border = Color(0xFFDBE5E2); // حدود teal فاتحة

  // تدرّج الأساسي للهيدر/الأسطح البارزة — يعطي إحساس عمق ثلاثي الأبعاد.
  static const primaryGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF578377), Color(0xFF3D5C54)],
  );

  // ظل ناعم ملوّن (بلون الأساسي الغامق) للكروت والعناصر العائمة.
  static List<BoxShadow> softShadow({
    double opacity = 0.12,
    double blur = 20,
    double y = 8,
  }) =>
      [
        BoxShadow(
          color: const Color(0xFF2A4640).withValues(alpha: opacity),
          blurRadius: blur,
          offset: Offset(0, y),
        ),
      ];
}

class AppTheme {
  static ThemeData light() {
    final base = ThemeData.light(useMaterial3: true);
    final textTheme = GoogleFonts.cairoTextTheme(base.textTheme).apply(
      bodyColor: AppColors.textPrimary,
      displayColor: AppColors.textPrimary,
    );

    return base.copyWith(
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.primary,
        primary: AppColors.primary,
        secondary: AppColors.accent,
        surface: AppColors.surface,
      ),
      scaffoldBackgroundColor: AppColors.surface,
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.onBrand,
        elevation: 4,
        scrolledUnderElevation: 4,
        shadowColor: const Color(0xFF2A4640).withValues(alpha: 0.35),
        centerTitle: true,
        toolbarHeight: 74,
        titleTextStyle: GoogleFonts.cairo(
          fontSize: 18,
          fontWeight: FontWeight.w800,
          color: AppColors.onBrand,
        ),
        // Smooth curved bottom edge on every AppBar across the app.
        shape: const CurvedHeaderShape(),
      ),
      // Cards float above the surface with a soft coloured shadow (3D depth).
      cardTheme: CardThemeData(
        color: AppColors.card,
        elevation: 6,
        shadowColor: const Color(0xFF2A4640).withValues(alpha: 0.18),
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        margin: EdgeInsets.zero,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.6),
        ),
      ),
      // Raised buttons with a coloured drop shadow for a tactile 3D feel.
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.onBrand,
          elevation: 6,
          shadowColor: AppColors.primary.withValues(alpha: 0.5),
          minimumSize: const Size(double.infinity, 54),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: GoogleFonts.cairo(fontSize: 16, fontWeight: FontWeight.w800),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.primary,
          minimumSize: const Size(double.infinity, 54),
          side: const BorderSide(color: AppColors.primary, width: 1.4),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: GoogleFonts.cairo(fontSize: 16, fontWeight: FontWeight.w800),
        ),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: Colors.white,
        selectedItemColor: AppColors.primary,
        unselectedItemColor: AppColors.textSecondary,
        type: BottomNavigationBarType.fixed,
      ),
    );
  }
}

/// AppBar shape with a smooth curved bottom edge: the centre dips down to the
/// bottom while the sides sweep up by [depth]. Applied to every AppBar via the
/// theme so all headers share the same curved look.
class CurvedHeaderShape extends ShapeBorder {
  final double depth;
  const CurvedHeaderShape({this.depth = 18});

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      getOuterPath(rect, textDirection: textDirection);

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) {
    return Path()
      ..moveTo(rect.left, rect.top)
      ..lineTo(rect.left, rect.bottom - depth)
      ..quadraticBezierTo(
        rect.center.dx,
        rect.bottom + depth,
        rect.right,
        rect.bottom - depth,
      )
      ..lineTo(rect.right, rect.top)
      ..close();
  }

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {}

  @override
  ShapeBorder scale(double t) => CurvedHeaderShape(depth: depth * t);
}
