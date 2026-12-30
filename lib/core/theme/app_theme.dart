import 'package:material_ui/material_ui.dart';

/// Every colour in the app comes from here.
abstract final class AppColors {
  static const ink = Color(0xFF10131F);
  static const inkRaised = Color(0xFF191D2C);
  static const inkLine = Color(0xFF2B3044);
  static const violet = Color(0xFF9B7BFF);
  static const violetDeep = Color(0xFF6340E0);
  static const cyan = Color(0xFF4FD8EB);

  /// The reader's own chat messages, in both themes.
  static const myBubble = violetDeep;
  static const onMyBubble = Colors.white;
  static const cyanDeep = Color(0xFF00687A);
  static const green = Color(0xFF7FDDA4);
  static const greenDeep = Color(0xFF1B6B3F);
  static const muted = Color(0xFFA7AEC4);
  static const paper = Color(0xFFF7F7FC);
  static const paperLine = Color(0xFFDFE0EC);
}

abstract final class AppSpacing {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 16.0;
  static const lg = 24.0;
  static const xl = 40.0;
  static const radius = 16.0;
}

abstract final class AppTheme {
  /// Arabic and Chinese glyphs come from these when the main font lacks them.
  static const _fallback = [
    'Noto Sans Arabic',
    'Geeza Pro',
    'Noto Sans SC',
    'PingFang SC',
    'Microsoft YaHei',
    'sans-serif',
  ];

  static ThemeData dark() => _build(
    const ColorScheme.dark(
      primary: AppColors.violet,
      onPrimary: AppColors.ink,
      primaryContainer: Color(0xFF33286A),
      onPrimaryContainer: Color(0xFFE6DEFF),
      secondary: AppColors.cyan,
      onSecondary: AppColors.ink,
      tertiary: AppColors.green,
      onTertiary: AppColors.ink,
      surface: AppColors.ink,
      onSurface: Colors.white,
      onSurfaceVariant: AppColors.muted,
      surfaceContainerLow: AppColors.inkRaised,
      surfaceContainer: AppColors.inkRaised,
      surfaceContainerHigh: Color(0xFF222739),
      surfaceContainerHighest: Color(0xFF2A3045),
      outline: Color(0xFF6B7390),
      outlineVariant: AppColors.inkLine,
    ),
  );

  static ThemeData light() => _build(
    const ColorScheme.light(
      primary: AppColors.violetDeep,
      onPrimary: Colors.white,
      primaryContainer: Color(0xFFE6DEFF),
      onPrimaryContainer: Color(0xFF22105F),
      secondary: AppColors.cyanDeep,
      onSecondary: Colors.white,
      tertiary: AppColors.greenDeep,
      onTertiary: Colors.white,
      surface: AppColors.paper,
      onSurface: AppColors.ink,
      onSurfaceVariant: Color(0xFF555C74),
      surfaceContainerLow: Colors.white,
      surfaceContainer: Colors.white,
      surfaceContainerHigh: Color(0xFFEFEFF7),
      surfaceContainerHighest: Color(0xFFE6E7F2),
      outline: Color(0xFF7A8199),
      outlineVariant: AppColors.paperLine,
    ),
  );

  static ThemeData _build(ColorScheme scheme) {
    final base = ThemeData(colorScheme: scheme, fontFamilyFallback: _fallback);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppSpacing.radius),
    );
    return base.copyWith(
      scaffoldBackgroundColor: scheme.surface,
      textTheme: base.textTheme.copyWith(
        // Generous line height keeps Arabic marks from being clipped.
        bodyLarge: base.textTheme.bodyLarge?.copyWith(height: 1.5),
        bodyMedium: base.textTheme.bodyMedium?.copyWith(height: 1.5),
      ),
      cardTheme: CardThemeData(
        color: scheme.surfaceContainerLow,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: shape.copyWith(side: BorderSide(color: scheme.outlineVariant)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerHigh,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radius),
          borderSide: BorderSide.none,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
