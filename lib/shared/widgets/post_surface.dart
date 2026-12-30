import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';

/// A post or discussion in its own colour: words on one side, and on the other
/// a narrow column with the flag and the votes.
class PostSurface extends StatelessWidget {
  const PostSurface({
    super.key,
    required this.colors,
    required this.content,
    required this.actions,
    required this.side,
  });

  final PostColors colors;
  final List<Widget> content;

  /// Small buttons under the words.
  final List<Widget> actions;
  final List<Widget> side;

  /// The flag or menu, two arrows and the score.
  static const _sideHeight = 144.0;

  @override
  Widget build(BuildContext context) => Card(
    color: colors.background,
    shape: AppShapes.card,
    child: Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(14, 6, 4, 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6,
        children: [
          Expanded(
            child: ConstrainedBox(
              // Keeps the buttons at the bottom when there are few words.
              constraints: const BoxConstraints(minHeight: _sideHeight),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: content,
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 6, bottom: 2),
                    child: Wrap(spacing: 7, runSpacing: 6, children: actions),
                  ),
                ],
              ),
            ),
          ),
          Column(mainAxisSize: MainAxisSize.min, children: side),
        ],
      ),
    ),
  );
}

/// A small button on a coloured post.
class PostButton extends StatelessWidget {
  const PostButton({
    super.key,
    required this.colors,
    required this.accent,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.description,
  });

  final PostColors colors;

  /// The icon's own colour.
  final Accent accent;
  final IconData icon;
  final String label;

  /// Read aloud, and shown on hover, where the label alone is too short.
  final String? description;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final button = TextButton.icon(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        backgroundColor: colors.button,
        foregroundColor: colors.onButton,
        iconColor: accent.color,
        minimumSize: const Size(44, 36),
        padding: const EdgeInsets.symmetric(horizontal: 11),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      icon: Icon(icon, size: 17),
      label: Text(label, semanticsLabel: description),
    );
    return description == null
        ? button
        : Tooltip(
            message: description,
            excludeFromSemantics: true,
            child: button,
          );
  }
}

/// A plain icon button in the side column.
ButtonStyle postIconStyle(PostColors colors, {bool chosen = false}) =>
    IconButton.styleFrom(
      foregroundColor: chosen ? colors.background : colors.foreground,
      backgroundColor: chosen ? colors.foreground : null,
      minimumSize: const Size.square(40),
      padding: EdgeInsets.zero,
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
