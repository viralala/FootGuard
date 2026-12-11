import 'package:flutter/material.dart';

import '../widgets/motion.dart';
import 'tokens.dart';

/// Text helpers. Headings = Anton (condensed caps), card titles = Newsreader, body = Geist,
/// labels = Geist Mono caps. Devanagari (Hindi / Marathi) falls back to Noto Sans Devanagari.
class T {
  T._();

  /// True while a Devanagari language is active: letter-spacing breaks conjunct shaping, and Anton has no
  /// Devanagari glyphs, so headings switch to a bold Devanagari face.
  static bool tight = false;

  static List<FontVariation> _wght(FontWeight? w) => [FontVariation('wght', (w ?? FontWeight.w400).value.toDouble())];

  /// Big condensed headings. Callers upper-case Latin text (`s.toUpperCase()`).
  static TextStyle display(double size, {Color? color, double height = 1.0}) => tight
      ? TextStyle(
          fontFamily: Tok.deva,
          fontSize: size * 0.9,
          height: height + 0.22,
          color: color,
          fontWeight: FontWeight.w700,
          fontVariations: _wght(FontWeight.w700),
        )
      : TextStyle(
          fontFamily: Tok.display,
          fontFamilyFallback: Tok.fallback,
          fontSize: size,
          height: height,
          color: color,
          fontWeight: FontWeight.w400,
          letterSpacing: size * 0.005,
        );

  static TextStyle serif(double size, {Color? color, FontStyle? style, double height = 1.15}) => TextStyle(
        fontFamily: Tok.serif,
        fontFamilyFallback: Tok.serifFallback,
        fontSize: size,
        height: tight ? height + 0.2 : height,
        color: color,
        fontStyle: style,
        fontVariations: _wght(FontWeight.w400),
      );

  static TextStyle mono(double size, {Color? color, double spacing = 0.08, FontWeight? weight}) => TextStyle(
        fontFamily: Tok.mono,
        fontFamilyFallback: Tok.fallback,
        fontSize: tight ? size * 1.12 : size,
        letterSpacing: tight ? 0 : size * spacing,
        color: color,
        fontWeight: weight,
        fontVariations: _wght(weight ?? FontWeight.w500),
        height: tight ? 1.5 : 1.3,
      );

  static TextStyle body(double size, {Color? color, FontWeight? weight, double height = 1.45}) => TextStyle(
        fontFamily: Tok.body,
        fontFamilyFallback: Tok.fallback,
        fontSize: size,
        color: color,
        fontWeight: weight,
        fontVariations: _wght(weight),
        height: tight ? height + 0.1 : height,
      );
}

ThemeData buildTheme(Brightness b) {
  final c = b == Brightness.dark ? FgColors.night : FgColors.day;
  final scheme = ColorScheme(
    brightness: b,
    primary: c.text,
    onPrimary: c.ink,
    secondary: Tok.cobalt,
    onSecondary: Colors.white,
    tertiary: Tok.green,
    onTertiary: Colors.white,
    error: c.danger,
    onError: Colors.white,
    surface: c.ink,
    onSurface: c.text,
    surfaceContainerHighest: c.surface2,
    surfaceContainer: c.surface,
    surfaceContainerLow: c.surface,
    surfaceContainerHigh: c.surface2,
    outline: c.line,
    outlineVariant: c.line,
  );
  final base = ThemeData(useMaterial3: true, brightness: b, colorScheme: scheme);
  final textTheme = base.textTheme.apply(
    fontFamily: Tok.body,
    bodyColor: c.text,
    displayColor: c.text,
  );
  TextStyle withFb(TextStyle? s) => (s ?? const TextStyle()).copyWith(fontFamilyFallback: Tok.fallback);
  const pill = StadiumBorder();

  return base.copyWith(
    scaffoldBackgroundColor: c.ink,
    canvasColor: c.ink,
    splashFactory: InkRipple.splashFactory,
    splashColor: c.text.withValues(alpha: 0.06),
    highlightColor: c.text.withValues(alpha: 0.04),
    hoverColor: c.text.withValues(alpha: 0.05),
    extensions: [c],
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: FgPageTransitionsBuilder(),
      TargetPlatform.iOS: FgPageTransitionsBuilder(),
      TargetPlatform.windows: FgPageTransitionsBuilder(),
      TargetPlatform.macOS: FgPageTransitionsBuilder(),
      TargetPlatform.linux: FgPageTransitionsBuilder(),
      TargetPlatform.fuchsia: FgPageTransitionsBuilder(),
    }),
    textTheme: textTheme.copyWith(
      bodyLarge: withFb(textTheme.bodyLarge).copyWith(fontSize: 18, height: 1.5),
      bodyMedium: withFb(textTheme.bodyMedium).copyWith(fontSize: 17, height: 1.5),
      bodySmall: withFb(textTheme.bodySmall).copyWith(fontSize: 15, color: c.muted),
      titleLarge: T.serif(28, color: c.text),
      titleMedium: withFb(textTheme.titleMedium).copyWith(fontSize: 18, fontWeight: FontWeight.w600),
      labelLarge: withFb(textTheme.labelLarge).copyWith(fontSize: 17, fontWeight: FontWeight.w600),
      headlineMedium: T.display(40, color: c.text),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: c.ink,
      surfaceTintColor: Colors.transparent,
      foregroundColor: c.text,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: T.display(26, color: c.text),
    ),
    dividerTheme: DividerThemeData(color: c.line, thickness: 1, space: 1),
    iconButtonTheme: IconButtonThemeData(style: IconButton.styleFrom(foregroundColor: c.text)),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: c.text,
        shape: pill,
        textStyle: T.body(16, weight: FontWeight.w600),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: c.text,
        foregroundColor: c.ink,
        shape: pill,
        textStyle: T.body(16, weight: FontWeight.w600),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: c.text,
        shape: pill,
        side: BorderSide(color: c.line),
        textStyle: T.body(16, weight: FontWeight.w600),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: Colors.transparent,
      selectedColor: c.text,
      disabledColor: c.surface,
      side: BorderSide(color: c.line),
      shape: pill,
      labelStyle: T.body(16, color: c.text),
      secondaryLabelStyle: T.body(16, color: c.ink),
      checkmarkColor: c.ink,
      showCheckmark: false,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? c.text : Colors.transparent),
      checkColor: WidgetStatePropertyAll(c.ink),
      side: BorderSide(color: c.muted, width: 1.6),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.surface,
      labelStyle: T.body(16, color: c.muted),
      floatingLabelStyle: T.mono(12, color: c.muted),
      hintStyle: T.body(16, color: c.muted),
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(Tok.rMd), borderSide: BorderSide(color: c.line)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(Tok.rMd), borderSide: BorderSide(color: c.line)),
      focusedBorder:
          OutlineInputBorder(borderRadius: BorderRadius.circular(Tok.rMd), borderSide: BorderSide(color: c.accent, width: 1.6)),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: c.text,
      contentTextStyle: T.body(16, color: c.ink),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Tok.rMd)),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: c.surface2,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Tok.rMd), side: BorderSide(color: c.line)),
      textStyle: T.body(16, color: c.text),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(color: c.text, borderRadius: BorderRadius.circular(8)),
      textStyle: T.mono(11.5, color: c.ink),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.white : c.muted),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Tok.cobalt : c.surface2),
      trackOutlineColor: WidgetStatePropertyAll(c.line),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: c.accent,
      inactiveTrackColor: c.line,
      thumbColor: c.text,
      trackHeight: 6,
      overlayColor: c.accent.withValues(alpha: 0.2),
      valueIndicatorColor: c.text,
      valueIndicatorTextStyle: T.mono(13, color: c.ink),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Tok.rCard)),
      titleTextStyle: T.serif(28, color: c.text),
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
      headerBackgroundColor: c.surface2,
      headerForegroundColor: c.text,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Tok.rCard)),
    ),
    timePickerTheme: TimePickerThemeData(
      backgroundColor: c.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Tok.rCard)),
    ),
    tabBarTheme: TabBarThemeData(
      dividerColor: c.line,
      indicatorColor: c.text,
      labelColor: c.text,
      unselectedLabelColor: c.muted,
      labelStyle: T.mono(12.5, color: c.text),
      unselectedLabelStyle: T.mono(12.5, color: c.muted),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: c.accent, circularTrackColor: c.line),
  );
}
