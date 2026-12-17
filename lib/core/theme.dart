import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../widgets/glass.dart';

/// Semantik ranglar — Apple (iOS) tizim ranglari asosida.
class AppColors {
  static const accent = Color(0xFF007AFF); // iOS systemBlue
  static const accentDark = Color(0xFF0A84FF);
  static const onAccent = Colors.white;
  static const income = Color(0xFF30B158); // systemGreen (yorug'da o'qiladigan)
  static const expense = Color(0xFFFF3B30); // systemRed
  static const debt = Color(0xFFFF9500); // systemOrange
  static const task = Color(0xFF5856D6); // systemIndigo
  static const goal = Color(0xFFAF52DE); // systemPurple
  static const stock = Color(0xFFA2845E); // systemBrown
  static const habit = Color(0xFFFF2D55); // systemPink
  static const teal = Color(0xFF30B0C7);

  /// Balans kartasi uchun chuqur ko'k-indigo gradient (Apple Card / Wallet uslubida).
  static const cardGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF1E6CF2), Color(0xFF3D4BD6), Color(0xFF5A3FC0)],
    stops: [0, 0.55, 1],
  );
}

class Gap {
  static const xs = SizedBox(height: 6, width: 6);
  static const s = SizedBox(height: 10, width: 10);
  static const m = SizedBox(height: 16, width: 16);
  static const l = SizedBox(height: 24, width: 24);
}

/// iOS'da tizim shrifti (SF Pro), boshqa platformalarda SF'ga eng yaqin Inter.
String? get appFontFamily =>
    (defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.macOS) ? null : 'Inter';

/// Butun ilova bo'ylab iOS kabi "prujinali" aylantirish.
class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();
  @override
  ScrollPhysics getScrollPhysics(BuildContext context) => const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics());
  @override
  Widget buildOverscrollIndicator(BuildContext context, Widget child, ScrollableDetails details) => child;
}

ThemeData buildTheme(Brightness b) {
  final dark = b == Brightness.dark;
  // iOS systemGroupedBackground / secondarySystemGroupedBackground / tertiary
  final surface = dark ? const Color(0xFF1C1C1E) : Colors.white;
  final surfaceHigh = dark ? const Color(0xFF2C2C2E) : const Color(0xFFEEEEF0);
  final outline = dark ? const Color(0xFF38383A) : const Color(0xFFD8D8DC);
  final text = dark ? Colors.white : Colors.black;
  final muted = dark ? const Color(0xFF98989F) : const Color(0xFF8A8A8E);
  final primary = dark ? AppColors.accentDark : AppColors.accent;

  final scheme = ColorScheme(
    brightness: b,
    primary: primary,
    onPrimary: Colors.white,
    primaryContainer: primary.withValues(alpha: 0.14),
    onPrimaryContainer: primary,
    secondary: AppColors.task,
    onSecondary: Colors.white,
    secondaryContainer: surface,
    onSecondaryContainer: primary,
    error: AppColors.expense,
    onError: Colors.white,
    surface: surface,
    onSurface: text,
    onSurfaceVariant: muted,
    surfaceContainerHighest: surfaceHigh,
    surfaceContainerHigh: surfaceHigh,
    surfaceContainer: surface,
    surfaceContainerLow: surface,
    outline: outline,
    outlineVariant: outline,
    shadow: Colors.black,
  );

  final font = appFontFamily;
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    brightness: b,
    fontFamily: font,
    actionIconTheme: ActionIconThemeData(
      backButtonIconBuilder: (_) => const Icon(CupertinoIcons.back, size: 28),
      closeButtonIconBuilder: (_) => const Icon(CupertinoIcons.xmark),
    ),
  );
  final t = base.textTheme;
  TextStyle? s(TextStyle? x, double size, FontWeight w, double ls) =>
      x?.copyWith(fontSize: size, fontWeight: w, letterSpacing: ls, color: text, fontFamily: font);

  return base.copyWith(
    // Fon har bir sahifada AppBackdrop orqali chiziladi (rangli "shisha" foni).
    scaffoldBackgroundColor: Colors.transparent,
    splashFactory: NoSplash.splashFactory,
    highlightColor: text.withValues(alpha: 0.05),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: GlassPageTransitionsBuilder(),
      TargetPlatform.iOS: GlassPageTransitionsBuilder(),
      TargetPlatform.macOS: GlassPageTransitionsBuilder(),
    }),
    cupertinoOverrideTheme: CupertinoThemeData(brightness: b, primaryColor: primary),
    textTheme: t.apply(bodyColor: text, displayColor: text).copyWith(
          // iOS tipografiya shkalasi: Large Title 34, Title1 28, Title2 22, Title3 20, Headline 17
          headlineLarge: s(t.headlineLarge, 34, FontWeight.w700, -0.9),
          headlineMedium: s(t.headlineMedium, 28, FontWeight.w700, -0.6),
          headlineSmall: s(t.headlineSmall, 22, FontWeight.w700, -0.4),
          titleLarge: s(t.titleLarge, 20, FontWeight.w600, -0.4),
          titleMedium: s(t.titleMedium, 17, FontWeight.w600, -0.3),
          titleSmall: s(t.titleSmall, 15, FontWeight.w600, -0.2),
          bodyLarge: s(t.bodyLarge, 17, FontWeight.w400, -0.3),
          bodyMedium: s(t.bodyMedium, 15, FontWeight.w400, -0.2),
          bodySmall: t.bodySmall?.copyWith(fontSize: 13, color: muted, letterSpacing: -0.1, fontFamily: font),
          labelLarge: s(t.labelLarge, 15, FontWeight.w600, -0.2),
        ),
    iconTheme: IconThemeData(color: primary),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      elevation: 0,
      centerTitle: true,
      foregroundColor: primary,
      iconTheme: IconThemeData(color: primary),
      actionsIconTheme: IconThemeData(color: primary),
      titleTextStyle: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: text, letterSpacing: -0.4, fontFamily: font),
    ),
    cardTheme: CardThemeData(
      color: surface,
      elevation: dark ? 0 : 1,
      shadowColor: Colors.black.withValues(alpha: 0.035),
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    dividerTheme: DividerThemeData(
        color: dark ? Colors.white.withValues(alpha: 0.12) : Colors.black.withValues(alpha: 0.10), thickness: 0.5, space: 0.5),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? Colors.white.withValues(alpha: 0.08) : Colors.white.withValues(alpha: 0.75),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: primary, width: 1.2)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      hintStyle: TextStyle(color: muted),
      labelStyle: TextStyle(color: muted),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: primary,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(52),
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, letterSpacing: -0.3, fontFamily: font),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: primary,
        backgroundColor: primary.withValues(alpha: dark ? 0.16 : 0.10),
        minimumSize: const Size.fromHeight(50),
        side: BorderSide.none,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, letterSpacing: -0.3, fontFamily: font),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: primary,
        textStyle: TextStyle(fontSize: 17, fontWeight: FontWeight.w400, letterSpacing: -0.3, fontFamily: font),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: primary,
      foregroundColor: Colors.white,
      elevation: 2,
      highlightElevation: 2,
      shape: const StadiumBorder(),
      extendedTextStyle: TextStyle(fontWeight: FontWeight.w600, fontSize: 16, fontFamily: font),
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: surfaceHigh,
      selectedColor: primary.withValues(alpha: dark ? 0.30 : 0.16),
      checkmarkColor: primary,
      side: BorderSide.none,
      shape: const StadiumBorder(),
      labelStyle: TextStyle(color: text, fontWeight: FontWeight.w500, fontFamily: font),
    ),
    checkboxTheme: CheckboxThemeData(
      shape: const CircleBorder(),
      side: BorderSide(color: muted, width: 1.5),
      fillColor: WidgetStateProperty.resolveWith((st) => st.contains(WidgetState.selected) ? primary : Colors.transparent),
      checkColor: const WidgetStatePropertyAll(Colors.white),
    ),
    radioTheme: RadioThemeData(fillColor: WidgetStatePropertyAll(primary)),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: primary, linearTrackColor: surfaceHigh),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: dark ? const Color(0xFF1C1C1E).withValues(alpha: 0.94) : const Color(0xFFF7F7FA).withValues(alpha: 0.95),
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: muted.withValues(alpha: 0.5),
      dragHandleSize: const Size(36, 5),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(14))),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: surface,
      surfaceTintColor: Colors.transparent,
      headerBackgroundColor: surface,
      headerForegroundColor: text,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    timePickerTheme: TimePickerThemeData(
      backgroundColor: surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: dark ? const Color(0xFF2C2C2E) : const Color(0xFF1C1C1E),
      contentTextStyle: TextStyle(color: Colors.white, fontWeight: FontWeight.w500, fontFamily: font),
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: muted,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      titleTextStyle: TextStyle(fontSize: 17, color: text, letterSpacing: -0.3, fontFamily: font),
      subtitleTextStyle: TextStyle(fontSize: 13, color: muted, fontFamily: font),
    ),
    // iOS UISwitch: yashil trek, oq dumaloq tugma, chegarasiz.
    switchTheme: SwitchThemeData(
      thumbColor: const WidgetStatePropertyAll(Colors.white),
      trackColor: WidgetStateProperty.resolveWith(
          (st) => st.contains(WidgetState.selected) ? const Color(0xFF34C759) : (dark ? const Color(0xFF39393D) : const Color(0xFFE9E9EA))),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      thumbIcon: const WidgetStatePropertyAll(Icon(null)),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        backgroundColor: surfaceHigh,
        selectedBackgroundColor: dark ? const Color(0xFF636366) : Colors.white,
        selectedForegroundColor: text,
        side: BorderSide.none,
      ),
    ),
  );
}
