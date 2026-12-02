import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';

/// مقاسات ثابتة على شبكة 4px: تُستخدم بدل الأرقام العشوائية داخل الواجهات.
class Insets {
  Insets._();
  static const double xs = 4, sm = 8, md = 12, lg = 16, xl = 24, xxl = 32;
  static const screen = EdgeInsets.symmetric(horizontal: 20);
}

/// أنصاف أقطار الزوايا حسب نوع العنصر.
class Radii {
  Radii._();
  static const field = BorderRadius.all(Radius.circular(12));
  static const card = BorderRadius.all(Radius.circular(18));
  static const banner = BorderRadius.all(Radius.circular(22));
  static const pill = BorderRadius.all(Radius.circular(999));
}

/// بناء ثيم التطبيق (فاتح وليلي).
///
/// الخطوط: Cairo للعناوين والأزرار، IBM Plex Sans Arabic للنصوص الطويلة.
/// الفواصل خطوط رفيعة بدل الظلال الثقيلة، والظلال إن وُجدت دافئة بلون الإسبريسو.
/// مرتبط بـ: app.dart (MaterialApp.theme / darkTheme).
class AppTheme {
  AppTheme._();

  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final bg = isDark ? AppColors.nightBg : AppColors.cream;
    final surface = isDark ? AppColors.nightSurface : AppColors.surface;
    final ink = isDark ? AppColors.nightText : AppColors.espresso;
    final muted = isDark ? AppColors.nightText.withValues(alpha: .6) : AppColors.inkMuted;
    final line = isDark ? AppColors.nightLine : AppColors.sand;
    final primary = isDark ? AppColors.terracottaNight : AppColors.terracotta;

    final scheme = ColorScheme(
      brightness: brightness,
      primary: primary,
      onPrimary: Colors.white,
      secondary: AppColors.saffron,
      onSecondary: AppColors.espresso,
      tertiary: AppColors.indigo,
      onTertiary: Colors.white,
      error: AppColors.error,
      onError: Colors.white,
      surface: surface,
      onSurface: ink,
      surfaceContainerHighest: isDark ? AppColors.nightLine : AppColors.sand,
      outline: line,
      outlineVariant: line,
    );

    final body = GoogleFonts.getTextTheme('IBM Plex Sans Arabic',
        ThemeData(brightness: brightness).textTheme.apply(bodyColor: ink, displayColor: ink));
    TextStyle cairo(double size, FontWeight w, {double height = 1.3, Color? color}) =>
        GoogleFonts.getFont('Cairo', fontSize: size, fontWeight: w, height: height, color: color ?? ink);

    final text = body.copyWith(
      displaySmall: cairo(34, FontWeight.w800, height: 1.15),
      headlineMedium: cairo(26, FontWeight.w800, height: 1.2),
      headlineSmall: cairo(22, FontWeight.w700),
      titleLarge: cairo(19, FontWeight.w700),
      titleMedium: cairo(16, FontWeight.w700),
      titleSmall: cairo(14, FontWeight.w700),
      labelLarge: cairo(15, FontWeight.w700),
      labelMedium: cairo(12, FontWeight.w600, color: muted),
      bodyLarge: body.bodyLarge?.copyWith(fontSize: 15, height: 1.6),
      bodyMedium: body.bodyMedium?.copyWith(fontSize: 14, height: 1.55),
      bodySmall: body.bodySmall?.copyWith(fontSize: 12, color: muted, height: 1.5),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: bg,
      textTheme: text,
      dividerTheme: DividerThemeData(color: line, thickness: 1, space: 1),
      splashFactory: InkSparkle.splashFactory,
      appBarTheme: AppBarTheme(
        backgroundColor: bg,
        foregroundColor: ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: text.titleLarge,
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: Radii.card, side: BorderSide(color: line)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        hintStyle: text.bodyMedium?.copyWith(color: muted),
        labelStyle: text.bodyMedium?.copyWith(color: muted),
        border: OutlineInputBorder(borderRadius: Radii.field, borderSide: BorderSide(color: line)),
        enabledBorder: OutlineInputBorder(borderRadius: Radii.field, borderSide: BorderSide(color: line)),
        focusedBorder: OutlineInputBorder(borderRadius: Radii.field, borderSide: BorderSide(color: primary, width: 1.6)),
        errorBorder: const OutlineInputBorder(borderRadius: Radii.field, borderSide: BorderSide(color: AppColors.error)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(52),
          shape: const RoundedRectangleBorder(borderRadius: Radii.field),
          textStyle: text.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: ink,
          minimumSize: const Size.fromHeight(52),
          side: BorderSide(color: line, width: 1.2),
          shape: const RoundedRectangleBorder(borderRadius: Radii.field),
          textStyle: text.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: isDark ? primary : AppColors.terracottaDeep, textStyle: text.labelLarge),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surface,
        selectedColor: primary.withValues(alpha: .14),
        side: BorderSide(color: line),
        shape: const RoundedRectangleBorder(borderRadius: Radii.pill),
        labelStyle: text.labelMedium?.copyWith(color: ink),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        indicatorColor: primary.withValues(alpha: .14),
        height: 68,
        labelTextStyle: WidgetStatePropertyAll(text.labelMedium?.copyWith(fontSize: 11)),
        surfaceTintColor: Colors.transparent,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      ),
      dialogTheme: DialogThemeData(backgroundColor: surface, shape: const RoundedRectangleBorder(borderRadius: Radii.card)),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark ? AppColors.nightText : AppColors.espresso,
        contentTextStyle: text.bodyMedium?.copyWith(color: isDark ? AppColors.espresso : AppColors.cream),
        shape: const RoundedRectangleBorder(borderRadius: Radii.field),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: ZoomPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      }),
    );
  }
}

/// اختصارات للوصول للألوان حسب الوضع الحالي (فاتح/ليلي) داخل أي واجهة.
extension ThemeX on BuildContext {
  ThemeData get theme => Theme.of(this);
  TextTheme get text => Theme.of(this).textTheme;
  ColorScheme get colors => Theme.of(this).colorScheme;
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
  Color get muted => isDark ? AppColors.nightText.withValues(alpha: .6) : AppColors.inkMuted;
  Color get line => isDark ? AppColors.nightLine : AppColors.sand;
}
