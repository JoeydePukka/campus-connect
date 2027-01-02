import 'package:material_ui/material_ui.dart';

import '../../features/messaging/domain/chat_theme.dart';

/// Every colour in the app comes from this file.
abstract final class AppColors {
  // Dark theme.
  static const night = Color(0xFF130F24);
  static const nightCard = Color(0xFF1E1936);
  static const nightRaised = Color(0xFF2A2447);
  static const nightLine = Color(0xFF372F5A);
  static const nightText = Color(0xFFF6F3FF);
  static const nightMuted = Color(0xFFB3ABD0);

  // Light theme.
  static const day = Color(0xFFF6F4FD);
  static const dayCard = Colors.white;
  static const dayRaised = Color(0xFFECE9F8);
  static const dayLine = Color(0xFFE1DCF2);
  static const ink = Color(0xFF1B1533);
  static const dayMuted = Color(0xFF5E587A);

  /// The brand colour, and the reader's own chat messages in the usual look.
  static const violetDeep = Color(0xFF5B34E6);
  static const myBubble = violetDeep;
  static const onMyBubble = Colors.white;
}

/// A colour for icons, links and words, with a quiet background for it.
@immutable
class Accent {
  const Accent(this.color, this.tint);
  final Color color;
  final Color tint;
}

/// The eight post colours, always in this order. A blue post is blue in both
/// themes, only bolder, softer or duller.
enum PostHue { persimmon, violet, blue, jade, yellow, pink, teal, lime }

/// Everything drawn on a coloured post. Every pair is checked in
/// `test/theme_test.dart`.
@immutable
class PostColors {
  const PostColors({
    required this.background,
    required this.foreground,
    required this.button,
    required this.onButton,
  });

  final Color background;

  /// Words, arrows and the flag. The two swap places on the chosen arrow.
  final Color foreground;

  /// The small buttons below the words.
  final Color button;
  final Color onButton;
}

/// The parts of the app that have their own colours. Groups are in Messages and
/// have no tab.
enum AppSection { home, anonymous, groups, messages, profile }

/// A section's header and tab.
@immutable
class SectionColors {
  const SectionColors({
    required this.background,
    required this.shade,
    required this.accent,
  });

  final Color background;

  /// Circles behind the title: always darker, so white stays readable.
  final Color shade;
  final Color foreground = Colors.white;

  /// The tab while another one is chosen.
  final Accent accent;
}

/// Colours that Material's own [ColorScheme] has no place for.
@immutable
class CampusColors extends ThemeExtension<CampusColors> {
  const CampusColors({
    required this.persimmon,
    required this.violet,
    required this.blue,
    required this.jade,
    required this.lamplight,
    required this.plum,
    required this.home,
    required this.anonymous,
    required this.sections,
    required this.bell,
    required this.badge,
  });

  static CampusColors of(BuildContext context) =>
      Theme.of(context).extension<CampusColors>()!;

  final Accent persimmon;
  final Accent violet;
  final Accent blue;
  final Accent jade;
  final Accent lamplight;
  final Accent plum;

  /// One for each [PostHue].
  final List<PostColors> home;
  final List<PostColors> anonymous;

  /// One for each [AppSection].
  final List<SectionColors> sections;
  SectionColors section(AppSection section) => sections[section.index];

  /// The bell in the header, on its own background.
  final Accent bell;

  /// Behind the white number on the bell.
  final Color badge;

  /// Worked out from the post's id alone, never from its author, so it is the
  /// same everywhere and says nothing about who wrote it.
  static PostHue hueOf(String id) {
    // Not hashCode, which may differ between devices.
    var hash = 0;
    for (final unit in id.codeUnits) {
      hash = (hash * 31 + unit) & 0x3fffffff;
    }
    return PostHue.values[hash % PostHue.values.length];
  }

  PostColors forPost(String id) => home[hueOf(id).index];
  PostColors forDiscussion(String id) => anonymous[hueOf(id).index];

  static List<PostColors> _posts(
    List<int> backgrounds, {
    required Color Function(PostHue hue) foreground,
    required Color button,
    required Color onButton,
  }) => [
    for (final hue in PostHue.values)
      PostColors(
        background: Color(backgrounds[hue.index]),
        foreground: foreground(hue),
        button: button,
        onButton: onButton,
      ),
  ];

  static final light = CampusColors(
    persimmon: const Accent(Color(0xFFC2371A), Color(0xFFFFE6DE)),
    violet: const Accent(AppColors.violetDeep, Color(0xFFEBE5FF)),
    blue: const Accent(Color(0xFF1B5BD8), Color(0xFFE0EBFF)),
    jade: const Accent(Color(0xFF0A7355), Color(0xFFD8F4E9)),
    lamplight: const Accent(Color(0xFF7A5200), Color(0xFFFFEFC2)),
    plum: const Accent(Color(0xFFB81F74), Color(0xFFFFE2F0)),
    home: _posts(
      const [
        0xFFD23C14, 0xFF6B3DF5, 0xFF1667E8, 0xFF07805C, //
        0xFFFFC93C, 0xFFD0247F, 0xFF0A7B93, 0xFFB5E048,
      ],
      foreground: (hue) => switch (hue) {
        PostHue.yellow || PostHue.lime => AppColors.ink,
        _ => Colors.white,
      },
      button: Colors.white,
      onButton: AppColors.ink,
    ),
    anonymous: _posts(
      const [
        0xFFFFCDBD, 0xFFDACFFF, 0xFFC5DCFF, 0xFFBFEBD9, //
        0xFFFFE7A8, 0xFFFFCEE4, 0xFFBEE5EC, 0xFFE2F2B8,
      ],
      foreground: (_) => AppColors.ink,
      button: Colors.white,
      onButton: AppColors.ink,
    ),
    sections: const [
      SectionColors(
        background: Color(0xFFD23C14),
        shade: Color(0xFFB02F0C),
        accent: Accent(Color(0xFFC2371A), Color(0xFFFFE6DE)),
      ),
      SectionColors(
        background: Color(0xFF6B3DF5),
        shade: Color(0xFF5529D1),
        accent: Accent(Color(0xFF5B34E6), Color(0xFFEBE5FF)),
      ),
      SectionColors(
        background: Color(0xFFB81F74),
        shade: Color(0xFF94165C),
        accent: Accent(Color(0xFFB81F74), Color(0xFFFFE2F0)),
      ),
      SectionColors(
        background: Color(0xFF1667E8),
        shade: Color(0xFF0F52BF),
        accent: Accent(Color(0xFF1B5BD8), Color(0xFFE0EBFF)),
      ),
      SectionColors(
        background: Color(0xFF07805C),
        shade: Color(0xFF056548),
        accent: Accent(Color(0xFF0A7355), Color(0xFFD8F4E9)),
      ),
    ],
    bell: const Accent(AppColors.ink, Color(0xFFFFC93C)),
    badge: const Color(0xFFD0247F),
  );

  static final dark = CampusColors(
    persimmon: const Accent(Color(0xFFFF8F70), Color(0xFF4F271B)),
    violet: const Accent(Color(0xFFAF98FF), Color(0xFF352A70)),
    blue: const Accent(Color(0xFF86B4FF), Color(0xFF1F3766)),
    jade: const Accent(Color(0xFF55DDAC), Color(0xFF10463A)),
    lamplight: const Accent(Color(0xFFFFD15C), Color(0xFF483A12)),
    plum: const Accent(Color(0xFFFF93C9), Color(0xFF50213D)),
    home: _dull,
    anonymous: _dull,
    sections: const [
      SectionColors(
        background: Color(0xFF6E3426),
        shade: Color(0xFF552619),
        accent: Accent(Color(0xFFFF8F70), Color(0xFF4F271B)),
      ),
      SectionColors(
        background: Color(0xFF46397F),
        shade: Color(0xFF352A66),
        accent: Accent(Color(0xFFAF98FF), Color(0xFF352A70)),
      ),
      SectionColors(
        background: Color(0xFF692F51),
        shade: Color(0xFF50213D),
        accent: Accent(Color(0xFFFF93C9), Color(0xFF50213D)),
      ),
      SectionColors(
        background: Color(0xFF28497A),
        shade: Color(0xFF1C375F),
        accent: Accent(Color(0xFF86B4FF), Color(0xFF1F3766)),
      ),
      SectionColors(
        background: Color(0xFF1F5848),
        shade: Color(0xFF164437),
        accent: Accent(Color(0xFF55DDAC), Color(0xFF10463A)),
      ),
    ],
    bell: const Accent(Color(0xFFFFD15C), Color(0xFF624E1E)),
    badge: const Color(0xFF8E3567),
  );

  static final _dull = _posts(
    const [
      0xFF6E3426, 0xFF46397F, 0xFF28497A, 0xFF1F5848, //
      0xFF624E1E, 0xFF692F51, 0xFF1F5361, 0xFF4A5825,
    ],
    foreground: (_) => Colors.white,
    button: AppColors.night,
    onButton: AppColors.nightText,
  );

  @override
  CampusColors copyWith({
    Accent? persimmon,
    Accent? violet,
    Accent? blue,
    Accent? jade,
    Accent? lamplight,
    Accent? plum,
    List<PostColors>? home,
    List<PostColors>? anonymous,
    List<SectionColors>? sections,
    Accent? bell,
    Color? badge,
  }) => CampusColors(
    persimmon: persimmon ?? this.persimmon,
    violet: violet ?? this.violet,
    blue: blue ?? this.blue,
    jade: jade ?? this.jade,
    lamplight: lamplight ?? this.lamplight,
    plum: plum ?? this.plum,
    home: home ?? this.home,
    anonymous: anonymous ?? this.anonymous,
    sections: sections ?? this.sections,
    bell: bell ?? this.bell,
    badge: badge ?? this.badge,
  );

  /// Switches halfway. Blending would pass through unreadable pairs.
  @override
  CampusColors lerp(CampusColors? other, double t) =>
      other == null || t < 0.5 ? this : other;
}

/// A chat's look: the reader's own messages, and the page behind the chat.
@immutable
class ChatColors {
  const ChatColors._(
    this.bubble, {
    this.onBubble = Colors.white,
    this.page,
    this.shade,
  });

  /// The same in both themes.
  final Color bubble;
  final Color onBubble;

  /// Null in the usual look, which has the background of its section.
  final Color? page;

  /// The shapes on [page].
  final Color? shade;

  static ChatColors of(ChatTheme theme, Brightness brightness) {
    final (bubble, day, dayShade, night, nightShade) = switch (theme) {
      ChatTheme.campus => (0, 0, 0, 0, 0),
      ChatTheme.ocean => //
      (0xFF1259CC, 0xFFE3EFFF, 0xFFD0E3FF, 0xFF0F1D36, 0xFF17294B),
      ChatTheme.forest => //
      (0xFF066E4F, 0xFFE4F6EE, 0xFFD0EEE2, 0xFF0D231D, 0xFF15342B),
      ChatTheme.sunset => //
      (0xFFAE2F15, 0xFFFFEDE4, 0xFFFFDFD0, 0xFF2B1611, 0xFF3D2019),
      ChatTheme.candy => //
      (0xFFB81C6E, 0xFFFFE9F4, 0xFFFFD8EA, 0xFF2B1221, 0xFF3F1B31),
      ChatTheme.lemon => //
      (0xFFFFC93C, 0xFFFFF7DF, 0xFFFFEDBC, 0xFF262010, 0xFF383018),
      ChatTheme.lagoon => //
      (0xFF086A7F, 0xFFE2F4F7, 0xFFCDEBF0, 0xFF0C2329, 0xFF13343D),
      ChatTheme.night => //
      (0xFF3D3670, 0xFFEAE8F4, 0xFFDBD7EC, 0xFF0B0817, 0xFF1D1838),
    };
    if (theme == ChatTheme.campus) {
      return const ChatColors._(
        AppColors.myBubble,
        onBubble: AppColors.onMyBubble,
      );
    }
    final light = brightness == Brightness.light;
    return ChatColors._(
      Color(bubble),
      onBubble: theme == ChatTheme.lemon ? AppColors.ink : Colors.white,
      page: Color(light ? day : night),
      shade: Color(light ? dayShade : nightShade),
    );
  }
}

/// One tight corner, where the words start, makes a card a speech bubble. It
/// changes sides in Arabic.
abstract final class AppShapes {
  static BorderRadiusDirectional speech(double radius) =>
      BorderRadiusDirectional.only(
        topStart: const Radius.circular(6),
        topEnd: Radius.circular(radius),
        bottomStart: Radius.circular(radius),
        bottomEnd: Radius.circular(radius),
      );

  static final card = RoundedRectangleBorder(borderRadius: speech(22));
  static final button = RoundedRectangleBorder(borderRadius: speech(24));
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

  /// Titles. Arabic and Chinese titles keep the fonts above.
  static const titleFont = 'Bricolage Grotesque';

  static ThemeData dark() => _build(
    ColorScheme.dark(
      primary: CampusColors.dark.violet.color,
      onPrimary: AppColors.night,
      primaryContainer: CampusColors.dark.violet.tint,
      onPrimaryContainer: AppColors.nightText,
      secondary: CampusColors.dark.blue.color,
      onSecondary: AppColors.night,
      secondaryContainer: CampusColors.dark.violet.tint,
      onSecondaryContainer: AppColors.nightText,
      tertiary: CampusColors.dark.jade.color,
      onTertiary: AppColors.night,
      error: const Color(0xFFFFB4AB),
      onError: AppColors.night,
      surface: AppColors.night,
      onSurface: AppColors.nightText,
      onSurfaceVariant: AppColors.nightMuted,
      surfaceContainerLow: AppColors.nightCard,
      surfaceContainer: AppColors.nightCard,
      surfaceContainerHigh: AppColors.nightRaised,
      surfaceContainerHighest: const Color(0xFF302950),
      outline: const Color(0xFF7F77A3),
      outlineVariant: AppColors.nightLine,
    ),
    CampusColors.dark,
  );

  static ThemeData light() => _build(
    ColorScheme.light(
      primary: CampusColors.light.violet.color,
      onPrimary: Colors.white,
      primaryContainer: CampusColors.light.violet.tint,
      onPrimaryContainer: AppColors.ink,
      secondary: CampusColors.light.blue.color,
      onSecondary: Colors.white,
      secondaryContainer: CampusColors.light.violet.tint,
      onSecondaryContainer: AppColors.ink,
      tertiary: CampusColors.light.jade.color,
      onTertiary: Colors.white,
      surface: AppColors.day,
      onSurface: AppColors.ink,
      onSurfaceVariant: AppColors.dayMuted,
      surfaceContainerLow: AppColors.dayCard,
      surfaceContainer: AppColors.dayCard,
      surfaceContainerHigh: AppColors.dayRaised,
      surfaceContainerHighest: const Color(0xFFE5E1F4),
      outline: const Color(0xFF7D769B),
      outlineVariant: AppColors.dayLine,
    ),
    CampusColors.light,
  );

  static ThemeData _build(ColorScheme scheme, CampusColors campus) {
    final base = ThemeData(colorScheme: scheme, fontFamilyFallback: _fallback);
    TextStyle? title(TextStyle? style) => style?.copyWith(
      fontFamily: titleFont,
      fontFamilyFallback: _fallback,
      fontWeight: FontWeight.w700,
    );
    final text = base.textTheme;
    return base.copyWith(
      scaffoldBackgroundColor: scheme.surface,
      extensions: [campus],
      textTheme: text.copyWith(
        displayLarge: title(text.displayLarge),
        displayMedium: title(text.displayMedium),
        displaySmall: title(text.displaySmall),
        headlineLarge: title(text.headlineLarge),
        headlineMedium: title(text.headlineMedium),
        headlineSmall: title(text.headlineSmall),
        titleLarge: title(text.titleLarge),
        // Generous line height keeps Arabic marks from being clipped.
        bodyLarge: text.bodyLarge?.copyWith(height: 1.5),
        bodyMedium: text.bodyMedium?.copyWith(height: 1.5),
      ),
      cardTheme: CardThemeData(
        color: scheme.surfaceContainerLow,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: AppShapes.card.copyWith(
          side: BorderSide(color: scheme.outlineVariant),
        ),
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
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: AppShapes.button,
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
