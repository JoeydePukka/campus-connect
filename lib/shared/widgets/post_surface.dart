import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';

/// A post or discussion in its own colour: words and photos on one side, and on
/// the other a narrow column with the flag and the votes.
class PostSurface extends StatelessWidget {
  const PostSurface({
    super.key,
    required this.colors,
    required this.header,
    required this.content,
    required this.actions,
    required this.menu,
    required this.votes,
  });

  final PostColors colors;

  /// Who wrote it, and when.
  final Widget header;
  final List<Widget> content;

  /// Small buttons under the content.
  final List<Widget> actions;

  /// The flag, or the author's own menu.
  final Widget menu;
  final Widget votes;

  @override
  Widget build(BuildContext context) => Card(
    color: colors.background,
    shape: AppShapes.card,
    child: Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(14, 6, 4, 6),
      child: _PostLayout(
        textDirection: Directionality.of(context),
        children: [
          header,
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: content,
          ),
          Wrap(spacing: 7, children: actions),
          menu,
          votes,
        ],
      ),
    ),
  );
}

/// Places, in this order: header, content, actions, menu and votes.
///
/// The votes are centred beside the content alone. In a short post there is no
/// room for that, and they stay between the menu and the bottom edge, so the
/// card does not grow. Rows and columns cannot do both.
class _PostLayout extends MultiChildRenderObjectWidget {
  const _PostLayout({required this.textDirection, required super.children});
  final TextDirection textDirection;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderPost(textDirection);

  @override
  void updateRenderObject(BuildContext context, _RenderPost renderObject) =>
      renderObject.textDirection = textDirection;
}

class _PostPart extends ContainerBoxParentData<RenderBox> {}

class _RenderPost extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _PostPart>,
        RenderBoxContainerDefaultsMixin<RenderBox, _PostPart> {
  _RenderPost(this._textDirection);

  static const _gap = 6.0;

  TextDirection _textDirection;
  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _PostPart) child.parentData = _PostPart();
  }

  @override
  void performLayout() {
    final [header, content, actions, menu, votes] = getChildrenAsList();
    final width = constraints.maxWidth;
    for (final child in [menu, votes]) {
      child.layout(const BoxConstraints(), parentUsesSize: true);
    }
    final side = math.max(menu.size.width, votes.size.width);
    final body = math.max(0.0, width - side - _gap);
    for (final child in [header, content, actions]) {
      child.layout(BoxConstraints.tightFor(width: body), parentUsesSize: true);
    }

    final height = math.max(
      header.size.height + content.size.height + actions.size.height,
      menu.size.height + votes.size.height,
    );
    final actionsTop = height - actions.size.height;
    final votesTop = ((header.size.height + actionsTop - votes.size.height) / 2)
        .clamp(menu.size.height, height - votes.size.height);

    final ltr = _textDirection == TextDirection.ltr;
    void place(RenderBox child, double x, double y) =>
        (child.parentData! as _PostPart).offset = Offset(x, y);
    final bodyLeft = ltr ? 0.0 : width - body;
    double sideLeft(RenderBox child) =>
        (ltr ? width - side : 0) + (side - child.size.width) / 2;
    place(header, bodyLeft, 0);
    place(content, bodyLeft, header.size.height);
    place(actions, bodyLeft, actionsTop);
    place(menu, sideLeft(menu), 0);
    place(votes, sideLeft(votes), votesTop);
    size = constraints.constrain(Size(width, height));
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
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
        minimumSize: const Size(48, 30),
        padding: const EdgeInsets.symmetric(horizontal: 11),
        visualDensity: VisualDensity.standard,
        // Looks 30 high, but can be tapped in 48.
        tapTargetSize: MaterialTapTargetSize.padded,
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
      minimumSize: const Size.square(44),
      padding: EdgeInsets.zero,
      visualDensity: VisualDensity.standard,
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
