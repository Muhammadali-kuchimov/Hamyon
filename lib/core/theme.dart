import 'package:flutter/material.dart';

/// Semantik ranglar — ikkala mavzuda ham bir xil ma'noda.
class AppColors {
  static const accent = Color(0xFFC9F24D); // asosiy urg'u (lime)
  static const onAccent = Color(0xFF0B0F14);
  static const income = Color(0xFF34D399);
  static const expense = Color(0xFFFB7185);
  static const debt = Color(0xFFFBBF24);
  static const task = Color(0xFF60A5FA);
  static const goal = Color(0xFFA78BFA);
  static const stock = Color(0xFFF59E0B);
  static const habit = Color(0xFFF97316);
}

class Gap {
  static const xs = SizedBox(height: 6, width: 6);
  static const s = SizedBox(height: 10, width: 10);
  static const m = SizedBox(height: 16, width: 16);
  static const l = SizedBox(height: 24, width: 24);
}

ThemeData buildTheme(Brightness b) {
  final dark = b == Brightness.dark;
  final bg = dark ? const Color(0xFF0B0F14) : const Color(0xFFF3F5F7);
  final surface = dark ? const Color(0xFF131A22) : Colors.white;
  final surfaceHigh = dark ? const Color(0xFF1B242E) : const Color(0xFFEDF0F3);
  final outline = dark ? const Color(0xFF26313D) : const Color(0xFFDDE2E8);
  final text = dark ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A);
  final muted = dark ? const Color(0xFF8B98A7) : const Color(0xFF64748B);
  final primary = dark ? AppColors.accent : const Color(0xFF4D7C0F);

  final scheme = ColorScheme(
    brightness: b,
    primary: primary,
    onPrimary: dark ? AppColors.onAccent : Colors.white,
    secondary: AppColors.task,
    onSecondary: Colors.white,
    error: AppColors.expense,
    onError: Colors.white,
    surface: surface,
    onSurface: text,
    onSurfaceVariant: muted,
    surfaceContainerHighest: surfaceHigh,
    surfaceContainerHigh: surfaceHigh,
    surfaceContainer: surface,
    outline: outline,
    outlineVariant: outline,
  );

  final base = ThemeData(useMaterial3: true, colorScheme: scheme, brightness: b);
  final radius = BorderRadius.circular(18);

  return base.copyWith(
    scaffoldBackgroundColor: bg,
    textTheme: base.textTheme.apply(bodyColor: text, displayColor: text).copyWith(
          headlineLarge: base.textTheme.headlineLarge?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.8, color: text),
          headlineMedium: base.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.6, color: text),
          titleLarge: base.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700, color: text),
          titleMedium: base.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600, color: text),
        ),
    appBarTheme: AppBarTheme(
      backgroundColor: bg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
      foregroundColor: text,
      titleTextStyle: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: text, letterSpacing: -0.4),
    ),
    cardTheme: CardThemeData(
      color: surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: outline)),
    ),
    dividerTheme: DividerThemeData(color: outline, thickness: 1, space: 1),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: surfaceHigh,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: primary, width: 1.5)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      hintStyle: TextStyle(color: muted),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(54),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(50),
        side: BorderSide(color: outline),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: surfaceHigh,
      selectedColor: primary.withValues(alpha: dark ? 0.28 : 0.20),
      checkmarkColor: text,
      side: BorderSide.none,
      shape: const StadiumBorder(),
      labelStyle: TextStyle(color: text, fontWeight: FontWeight.w600),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: surface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    ),
    dialogTheme: DialogThemeData(backgroundColor: surface, surfaceTintColor: Colors.transparent),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: surfaceHigh,
      contentTextStyle: TextStyle(color: text, fontWeight: FontWeight.w600),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    listTileTheme: ListTileThemeData(iconColor: muted, contentPadding: const EdgeInsets.symmetric(horizontal: 16)),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? (dark ? AppColors.onAccent : Colors.white) : muted),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? primary : surfaceHigh),
    ),
  );
}
