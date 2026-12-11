import 'package:flutter/material.dart';

/// Design tokens, taken from the marketing site (apps/website/src/styles/main.css):
/// charcoal ground, bone text, solid colour cards (cobalt / red / green / plum), cream pill buttons.
class Tok {
  Tok._();

  // Dark ground (default)
  static const ink = Color(0xFF191919);
  static const surface = Color(0xFF222222);
  static const surface2 = Color(0xFF2B2B2B);
  static const line = Color(0x24FBF8F3); // 14 %
  static const text = Color(0xFFFBF8F3);
  static const muted = Color(0xFFA19F9C); // 60 % bone on charcoal

  // Light ground
  static const dayInk = Color(0xFFFBF8F3);
  static const daySurface = Color(0xFFF1ECE3);
  static const daySurface2 = Color(0xFFE8E1D5);
  static const dayLine = Color(0x24191919);
  static const dayText = Color(0xFF191919);
  static const dayMuted = Color(0xFF68665F);

  // Solid card colours (same in both themes, bone text on top)
  static const cobalt = Color(0xFF1D4ED8);
  static const red = Color(0xFFA11D1D);
  static const green = Color(0xFF0F5F4B);
  static const plum = Color(0xFF3E2150);
  static const onCard = Color(0xFFFBF8F3);
  static const onCard2 = Color(0xD1FBF8F3); // 82 %

  // Legacy names used across the screens, mapped onto the new palette.
  static const violet = plum;
  static const blue = cobalt;
  static const mint = Color(0xFF5FD6A4); // bright "ok" fill (used with charcoal text)
  static const alert = Color(0xFFE5412F); // bright alert fill / hot spots

  // Heat-map palette: cool blue -> violet -> pink -> orange -> amber. Only for the foot map + legend.
  static const thermal = <Color>[
    Color(0xFF2B3BFF),
    Color(0xFF7A2CFF),
    Color(0xFFFF3D7F),
    Color(0xFFFF6A2B),
    Color(0xFFFFC94A),
  ];

  /// Chart series colours that read on both grounds.
  static const series = <Color>[
    Color(0xFF4F7BFF), // blue
    Color(0xFFE5612F), // orange
    Color(0xFF13A07A), // green
    Color(0xFFD9A514), // amber
    Color(0xFF9B5FD0), // violet
  ];

  // Status colours (fills / dots; use statusInk() for text)
  static const urgent = Color(0xFFE5412F);
  static const review = Color(0xFFF08A1C);
  static const watch = Color(0xFFF2C21B);
  static const noChange = Color(0xFF2FB98A);
  static const insufficient = Color(0xFF8E8C93);

  static Color status(String? s) {
    switch (s) {
      case 'urgent':
        return urgent;
      case 'review':
        return review;
      case 'watch':
        return watch;
      case 'no_change':
        return noChange;
      default:
        return insufficient;
    }
  }

  /// Solid card colour for a monitoring status (bone text on top, all >= 5:1).
  static Color statusCard(String? s) {
    switch (s) {
      case 'urgent':
        return red;
      case 'review':
        return const Color(0xFFB4530B);
      case 'watch':
        return const Color(0xFF8A5C00);
      case 'no_change':
        return green;
      default:
        return const Color(0xFF45433F);
    }
  }

  /// Sample the thermal palette at t in 0..1.
  static Color thermalAt(double t) {
    final v = t.clamp(0.0, 1.0) * (thermal.length - 1);
    final i = v.floor().clamp(0, thermal.length - 2);
    return Color.lerp(thermal[i], thermal[i + 1], v - i)!;
  }

  // Radii (site: 10 / 16 / 24)
  static const rSm = 10.0;
  static const rMd = 16.0;
  static const rCard = 24.0;
  static const rPill = 999.0;

  // Motion (site easing: cubic-bezier(0.22, 1, 0.36, 1))
  static const easeStrong = Cubic(0.22, 1, 0.36, 1);
  static const easeSoft = Cubic(0.22, 1, 0.36, 1);
  static const fast = Duration(milliseconds: 220);
  static const reveal = Duration(milliseconds: 700);

  // Fonts (bundled in assets/fonts)
  static const display = 'Anton';
  static const body = 'Geist';
  static const serif = 'Newsreader';
  static const mono = 'GeistMono';
  static const deva = 'NotoDevanagari';
  static const fallback = <String>['NotoDevanagari'];
  static const serifFallback = <String>['TiroDevanagari', 'NotoDevanagari'];
}

/// Theme-dependent colours, available via `context.fg`.
@immutable
class FgColors extends ThemeExtension<FgColors> {
  const FgColors({
    required this.ink,
    required this.surface,
    required this.surface2,
    required this.line,
    required this.text,
    required this.muted,
    required this.accent,
    required this.ok,
    required this.warn,
    required this.danger,
    required this.isDark,
  });

  final Color ink, surface, surface2, line, text, muted;

  /// Link / chart accent on the page ground (site: --accent).
  final Color accent;

  /// Readable text colours for ok / warning / alert on the page ground.
  final Color ok, warn, danger;
  final bool isDark;

  static const night = FgColors(
      ink: Tok.ink,
      surface: Tok.surface,
      surface2: Tok.surface2,
      line: Tok.line,
      text: Tok.text,
      muted: Tok.muted,
      accent: Color(0xFF8AA9FF),
      ok: Color(0xFF5FD6A4),
      warn: Color(0xFFFACC15),
      danger: Color(0xFFFF7A6B),
      isDark: true);
  static const day = FgColors(
      ink: Tok.dayInk,
      surface: Tok.daySurface,
      surface2: Tok.daySurface2,
      line: Tok.dayLine,
      text: Tok.dayText,
      muted: Tok.dayMuted,
      accent: Color(0xFF1D4ED8),
      ok: Color(0xFF0F7A5C),
      warn: Color(0xFFA16207),
      danger: Color(0xFFB42318),
      isDark: false);

  @override
  FgColors copyWith({
    Color? ink,
    Color? surface,
    Color? surface2,
    Color? line,
    Color? text,
    Color? muted,
    Color? accent,
    Color? ok,
    Color? warn,
    Color? danger,
    bool? isDark,
  }) =>
      FgColors(
        ink: ink ?? this.ink,
        surface: surface ?? this.surface,
        surface2: surface2 ?? this.surface2,
        line: line ?? this.line,
        text: text ?? this.text,
        muted: muted ?? this.muted,
        accent: accent ?? this.accent,
        ok: ok ?? this.ok,
        warn: warn ?? this.warn,
        danger: danger ?? this.danger,
        isDark: isDark ?? this.isDark,
      );

  @override
  FgColors lerp(ThemeExtension<FgColors>? other, double t) {
    if (other is! FgColors) return this;
    return FgColors(
      ink: Color.lerp(ink, other.ink, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surface2: Color.lerp(surface2, other.surface2, t)!,
      line: Color.lerp(line, other.line, t)!,
      text: Color.lerp(text, other.text, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      ok: Color.lerp(ok, other.ok, t)!,
      warn: Color.lerp(warn, other.warn, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      isDark: t < 0.5 ? isDark : other.isDark,
    );
  }
}

extension FgContext on BuildContext {
  FgColors get fg => Theme.of(this).extension<FgColors>() ?? FgColors.night;
}

/// Status text colour that stays readable on both grounds.
Color statusInk(BuildContext context, String? status) {
  final dark = context.fg.isDark;
  switch (status) {
    case 'urgent':
      return dark ? const Color(0xFFFF7A6B) : const Color(0xFFB42318);
    case 'review':
      return dark ? const Color(0xFFFFA94D) : const Color(0xFFB45309);
    case 'watch':
      return dark ? const Color(0xFFFACC15) : const Color(0xFF8A5A00);
    case 'no_change':
      return dark ? const Color(0xFF5FD6A4) : const Color(0xFF0F7A5C);
    default:
      return context.fg.muted;
  }
}

/// Maps the bright alert / review / watch / ok fills to a darker twin when they are used as text or thin
/// icons on the light ground. Other colours pass through unchanged.
Color legible(BuildContext context, Color c) {
  if (context.fg.isDark) return c;
  if (c == Tok.alert || c == Tok.urgent) return const Color(0xFFB42318);
  if (c == Tok.review) return const Color(0xFFB45309);
  if (c == Tok.watch) return const Color(0xFF8A5C00);
  if (c == Tok.mint || c == Tok.noChange) return const Color(0xFF0F7A5C);
  return c;
}
