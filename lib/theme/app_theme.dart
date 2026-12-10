import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'tokens.dart';

/// Palette exposed to widgets through the theme so Senior Safety Mode can
/// swap in a higher-contrast set without every widget knowing about it.
@immutable
class CpPalette extends ThemeExtension<CpPalette> {
  const CpPalette({
    required this.canvas,
    required this.paper,
    required this.border,
    required this.ink,
    required this.muted,
    required this.navy,
    required this.quietBlue,
    required this.spark,
    required this.sparkText,
    required this.sparkSoft,
    required this.blueSoft,
    required this.warm,
    required this.warmSoft,
    required this.success,
    required this.successSoft,
  });

  final Color canvas, paper, border, ink, muted, navy, quietBlue, spark;
  final Color sparkText, sparkSoft, blueSoft, warm, warmSoft, success, successSoft;

  static const standard = CpPalette(
    canvas: CpColors.canvas,
    paper: CpColors.paper,
    border: CpColors.pebble,
    ink: CpColors.ink,
    muted: CpColors.muted,
    navy: CpColors.navy,
    quietBlue: CpColors.quietBlue,
    spark: CpColors.spark,
    sparkText: CpColors.sparkText,
    sparkSoft: CpColors.sparkSoft,
    blueSoft: CpColors.blueSoft,
    warm: CpColors.warm,
    warmSoft: CpColors.warmSoft,
    success: CpColors.success,
    successSoft: CpColors.successSoft,
  );

  /// Senior Safety Mode: darker text and borders, same brand.
  static const highContrast = CpPalette(
    canvas: CpColors.canvas,
    paper: Color(0xFFFFFFFF),
    border: Color(0xFF8E877D),
    ink: CpColors.navy,
    muted: Color(0xFF2E3A44),
    navy: CpColors.navy,
    quietBlue: Color(0xFF3F5D70),
    spark: Color(0xFF0B6BAE),
    sparkText: Color(0xFF08548A),
    sparkSoft: CpColors.sparkSoft,
    blueSoft: CpColors.blueSoft,
    warm: Color(0xFF8A3F10),
    warmSoft: CpColors.warmSoft,
    success: CpColors.success,
    successSoft: CpColors.successSoft,
  );

  @override
  CpPalette copyWith() => this;

  @override
  CpPalette lerp(ThemeExtension<CpPalette>? other, double t) => (other is CpPalette && t >= 0.5) ? other : this;
}

extension CpContext on BuildContext {
  CpPalette get cp => Theme.of(this).extension<CpPalette>() ?? CpPalette.standard;
  TextTheme get text => Theme.of(this).textTheme;
}

ThemeData buildCpTheme({bool highContrast = false}) {
  final p = highContrast ? CpPalette.highContrast : CpPalette.standard;

  TextStyle heading(double size, FontWeight weight) =>
      GoogleFonts.manrope(fontSize: size, fontWeight: weight, color: p.navy, height: 1.25);
  TextStyle body(double size, FontWeight weight, {Color? color, double height = 1.45}) =>
      GoogleFonts.inter(fontSize: size, fontWeight: weight, color: color ?? p.ink, height: height);

  final textTheme = TextTheme(
    displaySmall: heading(32, FontWeight.w800),
    headlineMedium: heading(26, FontWeight.w800),
    headlineSmall: heading(22, FontWeight.w700),
    titleLarge: heading(18, FontWeight.w700),
    titleMedium: body(16, FontWeight.w600),
    titleSmall: body(15, FontWeight.w600),
    bodyLarge: body(17, FontWeight.w400),
    bodyMedium: body(15, FontWeight.w400),
    bodySmall: body(13, FontWeight.w400, color: p.muted),
    labelLarge: body(15, FontWeight.w600, height: 1.2),
    labelMedium: body(13, FontWeight.w600, height: 1.2),
    labelSmall: body(12, FontWeight.w600, height: 1.2),
  );

  final scheme = ColorScheme(
    brightness: Brightness.light,
    primary: p.navy,
    onPrimary: p.paper,
    secondary: p.spark,
    onSecondary: Colors.white,
    error: p.warm,
    onError: Colors.white,
    surface: p.paper,
    onSurface: p.ink,
    outline: p.border,
    outlineVariant: p.border,
    onSurfaceVariant: p.muted,
    primaryContainer: p.sparkSoft,
    onPrimaryContainer: p.navy,
    surfaceTint: Colors.transparent,
  );

  final buttonShape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(CpRadius.button));
  bool selected(Set<WidgetState> s) => s.contains(WidgetState.selected);

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: p.canvas,
    textTheme: textTheme,
    extensions: [p],
    appBarTheme: AppBarTheme(
      backgroundColor: p.canvas,
      foregroundColor: p.navy,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: heading(18, FontWeight.w700),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: p.navy,
        foregroundColor: p.paper,
        disabledBackgroundColor: p.border,
        disabledForegroundColor: p.muted,
        minimumSize: const Size(64, 50),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        shape: buttonShape,
        textStyle: body(15, FontWeight.w600, height: 1.2),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: p.navy,
        backgroundColor: p.paper,
        side: BorderSide(color: p.border),
        minimumSize: const Size(64, 48),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        shape: buttonShape,
        textStyle: body(15, FontWeight.w600, height: 1.2),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: p.navy,
        minimumSize: const Size(44, 44),
        textStyle: body(15, FontWeight.w600, height: 1.2),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: p.paper,
      surfaceTintColor: Colors.transparent,
      indicatorColor: p.sparkSoft,
      height: 68,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => body(12, selected(s) ? FontWeight.w700 : FontWeight.w500,
            color: selected(s) ? p.navy : p.muted, height: 1.2),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(color: selected(s) ? p.navy : p.muted),
      ),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith((s) => selected(s) ? p.navy : null),
      side: BorderSide(color: p.muted, width: 1.5),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => selected(s) ? p.paper : p.muted),
      trackColor: WidgetStateProperty.resolveWith((s) => selected(s) ? p.navy : p.border),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: p.navy,
      inactiveTrackColor: p.border,
      thumbColor: p.navy,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: p.spark,
      linearTrackColor: p.border,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: p.navy,
      contentTextStyle: body(14, FontWeight.w500, color: p.paper),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.paper,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(CpRadius.sheet)),
      ),
    ),
    dividerTheme: DividerThemeData(color: p.border, thickness: 1, space: 1),
    listTileTheme: ListTileThemeData(
      iconColor: p.navy,
      textColor: p.ink,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
  );
}
