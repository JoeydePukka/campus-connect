/// The looks a student can give a chat. Only they see it. The server keeps
/// [name]; never rename one. Colours are in `core/theme/app_theme.dart`.
enum ChatTheme {
  campus,
  ocean,
  forest,
  sunset,
  candy,
  lemon,
  lagoon,
  night;

  /// The usual look for a chat without one, or with one from a newer app.
  static ChatTheme named(String? name) =>
      values.asNameMap()[name] ?? ChatTheme.campus;
}
