import 'package:flutter/material.dart';

/// Semantic color tokens untuk memastikan Dark Mode & Light Mode 100% sinkron
/// di seluruh layar (Beranda, Belajar, Pengingat, Wallpaper, & Bottom Navbar).
@immutable
class AppColors extends ThemeExtension<AppColors> {
  final Color bg;
  final Color surface;
  final Color surface2;
  final Color surfaceInset;
  final Color border;
  final Color borderStrong;
  final Color text;
  final Color muted;
  final Color accent;
  final Color accentSoft;
  final Color accentText;
  final Color success;
  final Color successSoft;
  final Color navBg;
  final Color navIconActive;
  final Color navIconInactive;

  const AppColors({
    required this.bg,
    required this.surface,
    required this.surface2,
    required this.surfaceInset,
    required this.border,
    required this.borderStrong,
    required this.text,
    required this.muted,
    required this.accent,
    required this.accentSoft,
    required this.accentText,
    required this.success,
    required this.successSoft,
    required this.navBg,
    required this.navIconActive,
    required this.navIconInactive,
  });

  static const AppColors dark = AppColors(
    bg: Color(0xFF121316),
    surface: Color(0xFF1C1E24),
    surface2: Color(0xFF252830),
    surfaceInset: Color(0x0AFFFFFF),
    border: Color(0x17FFFFFF),
    borderStrong: Color(0x33FFFFFF),
    text: Color(0xFFF3F4F6),
    muted: Color(0x9EFFFFFF),
    accent: Color(0xFFE06351),
    accentSoft: Color(0x2BE06351),
    accentText: Color(0xFFFF9B8C),
    success: Color(0xFF4ADE80),
    successSoft: Color(0x224ADE80),
    navBg: Color(0xFF16181D),
    navIconActive: Color(0xFFFFFFFF),
    navIconInactive: Color(0x73FFFFFF),
  );

  static const AppColors light = AppColors(
    bg: Color(0xFFF4F5F7),
    surface: Color(0xFFFFFFFF),
    surface2: Color(0xFFECEEF2),
    surfaceInset: Color(0x0C111317),
    border: Color(0x17111317),
    borderStrong: Color(0x38111317),
    text: Color(0xFF111317),
    muted: Color(0x99111317),
    accent: Color(0xFFD95543),
    accentSoft: Color(0x1FD95543),
    accentText: Color(0xFFB83D2C),
    success: Color(0xFF16A34A),
    successSoft: Color(0x1F16A34A),
    navBg: Color(0xFFFFFFFF),
    navIconActive: Color(0xFF111317),
    navIconInactive: Color(0x6B111317),
  );

  static AppColors of(BuildContext context) {
    return Theme.of(context).extension<AppColors>() ??
        (Theme.of(context).brightness == Brightness.dark ? dark : light);
  }

  @override
  AppColors copyWith({
    Color? bg,
    Color? surface,
    Color? surface2,
    Color? surfaceInset,
    Color? border,
    Color? borderStrong,
    Color? text,
    Color? muted,
    Color? accent,
    Color? accentSoft,
    Color? accentText,
    Color? success,
    Color? successSoft,
    Color? navBg,
    Color? navIconActive,
    Color? navIconInactive,
  }) {
    return AppColors(
      bg: bg ?? this.bg,
      surface: surface ?? this.surface,
      surface2: surface2 ?? this.surface2,
      surfaceInset: surfaceInset ?? this.surfaceInset,
      border: border ?? this.border,
      borderStrong: borderStrong ?? this.borderStrong,
      text: text ?? this.text,
      muted: muted ?? this.muted,
      accent: accent ?? this.accent,
      accentSoft: accentSoft ?? this.accentSoft,
      accentText: accentText ?? this.accentText,
      success: success ?? this.success,
      successSoft: successSoft ?? this.successSoft,
      navBg: navBg ?? this.navBg,
      navIconActive: navIconActive ?? this.navIconActive,
      navIconInactive: navIconInactive ?? this.navIconInactive,
    );
  }

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    return AppColors(
      bg: Color.lerp(bg, other.bg, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surface2: Color.lerp(surface2, other.surface2, t)!,
      surfaceInset: Color.lerp(surfaceInset, other.surfaceInset, t)!,
      border: Color.lerp(border, other.border, t)!,
      borderStrong: Color.lerp(borderStrong, other.borderStrong, t)!,
      text: Color.lerp(text, other.text, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t)!,
      accentText: Color.lerp(accentText, other.accentText, t)!,
      success: Color.lerp(success, other.success, t)!,
      successSoft: Color.lerp(successSoft, other.successSoft, t)!,
      navBg: Color.lerp(navBg, other.navBg, t)!,
      navIconActive: Color.lerp(navIconActive, other.navIconActive, t)!,
      navIconInactive: Color.lerp(navIconInactive, other.navIconInactive, t)!,
    );
  }
}

class AppTheme {
  static ThemeData darkTheme() {
    const c = AppColors.dark;
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: c.bg,
      colorScheme: ColorScheme.fromSeed(
        seedColor: c.accent,
        brightness: Brightness.dark,
        surface: c.surface,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: c.text,
      ),
      iconTheme: IconThemeData(color: c.navIconActive),
      extensions: const [AppColors.dark],
    );
  }

  static ThemeData lightTheme() {
    const c = AppColors.light;
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: c.bg,
      colorScheme: ColorScheme.fromSeed(
        seedColor: c.accent,
        brightness: Brightness.light,
        surface: c.surface,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: c.text,
      ),
      iconTheme: IconThemeData(color: c.navIconActive),
      extensions: const [AppColors.light],
    );
  }
}
