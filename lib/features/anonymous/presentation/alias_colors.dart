import 'package:material_ui/material_ui.dart';

/// The colours of one alias in one discussion.
///
/// Worked out from the discussion's id and the alias number alone, so they are
/// the same on every device and after every restart, and nothing is stored.
/// Each discussion starts elsewhere on the colour wheel: being violet in two of
/// them says nothing about being the same student.
class AliasColors {
  const AliasColors._({required this.name, required this.bubble});

  factory AliasColors.of(BuildContext context, String threadId, int alias) =>
      AliasColors.from(threadId, alias, Theme.of(context).brightness);

  factory AliasColors.from(String threadId, int alias, Brightness brightness) {
    final hue = _hue(threadId, alias);
    final dark = brightness == Brightness.dark;
    // Hues differ in brightness, so each is adjusted until it reads equally
    // well on every bubble. The limits give at least 4.5 to 1; see the test.
    var lightness = dark ? 0.6 : 0.5;
    Color name() => HSLColor.fromAHSL(1, hue, 0.8, lightness).toColor();
    if (dark) {
      while (name().computeLuminance() < 0.44) {
        lightness += 0.01;
      }
    } else {
      while (name().computeLuminance() > 0.11) {
        lightness -= 0.01;
      }
    }
    return AliasColors._(
      name: name(),
      bubble: HSLColor.fromAHSL(
        1,
        hue,
        dark ? 0.32 : 0.55,
        dark ? 0.17 : 0.935,
      ).toColor(),
    );
  }

  /// For the alias itself and for mentions of it.
  final Color name;

  /// Behind its comments.
  final Color bubble;

  /// Spaced by how different they look, not evenly.
  static const _hues = [0, 24, 45, 75, 130, 165, 188, 210, 235, 265, 295, 330];

  static double _hue(String threadId, int alias) {
    // Not hashCode, which may differ between devices.
    var start = 0;
    for (final unit in threadId.codeUnits) {
      start = (start * 31 + unit) & 0x3fffffff;
    }
    // Steps of 5 visit all 12 and keep neighbours far apart. After that, each
    // round lies between the hues before it.
    final hue = _hues[(start + alias * 5) % _hues.length];
    return (hue + (alias ~/ _hues.length) * 8.0) % 360;
  }
}
