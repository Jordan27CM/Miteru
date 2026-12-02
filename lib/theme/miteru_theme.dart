import 'package:flutter/material.dart';

/// Tokens del sistema de diseño Miteru (tema oscuro).
class MiteruColors {
  static const bg000 = Color(0xFF0F0D0C);
  static const bg100 = Color(0xFF181513);
  static const bg200 = Color(0xFF231F1C);
  static const line = Color(0xFF2E2925);
  static const lineStrong = Color(0xFF5A524B);
  static const ink = Color(0xFFF4EFE8);
  static const inkMuted = Color(0xFFA89F95);
  static const inkFaint = Color(0xFF958C82);
  static const brand = Color(0xFFFF6A45);
  static const onBrand = Color(0xFF1A0B06);
  static const brandSoft = Color(0xFF3A1A12);
  static const brandText = Color(0xFFFF8A6B);
  static const score = Color(0xFFF2B84B);
  static const success = Color(0xFF5CC98A);
  static const danger = Color(0xFFFF7A7A);
  static const scrim = Color(0xC70F0D0C);
  static const onScrim = Color(0xFFFFFFFF);
}

/// Shippori Mincho B1 para títulos de serie y la marca.
TextStyle miteruDisplay({double fontSize = 28, Color color = MiteruColors.ink}) =>
    TextStyle(fontFamily: 'ShipporiMinchoB1', fontSize: fontSize, fontWeight: FontWeight.w700, color: color);

ThemeData miteruTheme() {
  const pill = StadiumBorder();
  final base = ThemeData(useMaterial3: true, brightness: Brightness.dark, fontFamily: 'Manrope');
  return base.copyWith(
    scaffoldBackgroundColor: MiteruColors.bg000,
    canvasColor: MiteruColors.bg000,
    colorScheme: const ColorScheme.dark(
      primary: MiteruColors.brand,
      onPrimary: MiteruColors.onBrand,
      secondary: MiteruColors.brandText,
      onSecondary: MiteruColors.onBrand,
      surface: MiteruColors.bg100,
      onSurface: MiteruColors.ink,
      error: MiteruColors.danger,
      outline: MiteruColors.lineStrong,
      outlineVariant: MiteruColors.line,
    ),
    textTheme: base.textTheme.apply(
      fontFamily: 'Manrope',
      bodyColor: MiteruColors.ink,
      displayColor: MiteruColors.ink,
    ),
    appBarTheme: const AppBarTheme(backgroundColor: MiteruColors.bg000, foregroundColor: MiteruColors.ink),
    dividerColor: MiteruColors.line,
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: MiteruColors.brand),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: MiteruColors.brand,
        foregroundColor: MiteruColors.onBrand,
        minimumSize: const Size(44, 44),
        shape: pill,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: MiteruColors.brand,
        foregroundColor: MiteruColors.onBrand,
        minimumSize: const Size(44, 44),
        shape: pill,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: MiteruColors.ink,
        side: const BorderSide(color: MiteruColors.lineStrong),
        minimumSize: const Size(44, 44),
        shape: pill,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: MiteruColors.brandText),
    ),
    chipTheme: const ChipThemeData(
      backgroundColor: MiteruColors.bg200,
      selectedColor: MiteruColors.brandSoft,
      side: BorderSide(color: MiteruColors.line),
      shape: pill,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: MiteruColors.bg200,
      hintStyle: const TextStyle(color: MiteruColors.inkFaint),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: MiteruColors.brand),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: MiteruColors.bg200,
      contentTextStyle: TextStyle(color: MiteruColors.ink),
    ),
    dialogTheme: const DialogThemeData(backgroundColor: MiteruColors.bg100),
    bottomSheetTheme: const BottomSheetThemeData(backgroundColor: MiteruColors.bg100),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: MiteruColors.bg100,
      indicatorColor: MiteruColors.brandSoft,
      iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
            color: s.contains(WidgetState.selected) ? MiteruColors.brandText : MiteruColors.inkMuted,
          )),
      labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(fontFamily: 'Manrope', 
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: s.contains(WidgetState.selected) ? MiteruColors.brandText : MiteruColors.inkMuted,
          )),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: MiteruColors.bg100,
      indicatorColor: MiteruColors.bg200,
      selectedIconTheme: const IconThemeData(color: MiteruColors.ink),
      unselectedIconTheme: const IconThemeData(color: MiteruColors.inkMuted),
      selectedLabelTextStyle: TextStyle(fontFamily: 'Manrope', color: MiteruColors.ink, fontWeight: FontWeight.w600),
      unselectedLabelTextStyle: TextStyle(fontFamily: 'Manrope', color: MiteruColors.inkMuted),
    ),
  );
}
