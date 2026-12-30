import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/responsive/breakpoints.dart';
import '../../core/theme/app_theme.dart';

/// The top of a screen, in the colour of its section. On phones it fills the
/// top; on wider screens it is a band as wide as the content.
class AppHeader extends StatelessWidget implements PreferredSizeWidget {
  const AppHeader({
    super.key,
    required this.section,
    required this.title,
    this.leading,
    this.actions,
    this.fullWidth = false,
  });

  final AppSection section;
  final String title;
  final Widget? leading;
  final List<Widget>? actions;

  /// For screens whose content is not limited in width.
  final bool fullWidth;

  static const _height = 60.0;
  static const _gap = AppSpacing.md;
  static const _radius = Radius.circular(26);

  /// The most it needs. On phones it takes less.
  @override
  Size get preferredSize => const Size.fromHeight(_height + _gap);

  @override
  Widget build(BuildContext context) {
    final colors = CampusColors.of(context).section(section);
    final compact = Breakpoints.of(context) == ScreenSize.compact;
    final shape = RoundedRectangleBorder(
      borderRadius: compact
          ? const BorderRadius.vertical(bottom: _radius)
          : const BorderRadius.all(_radius),
    );
    final bar = AppBar(
      primary: compact,
      toolbarHeight: _height,
      centerTitle: true,
      backgroundColor: colors.background,
      foregroundColor: colors.foreground,
      elevation: 0,
      scrolledUnderElevation: 0,
      systemOverlayStyle: SystemUiOverlayStyle.light,
      shape: shape,
      // The bar's own clipping leaves this out, so the circles would cover the
      // page below.
      flexibleSpace: ClipPath(
        clipper: ShapeBorderClipper(shape: shape),
        child: CustomPaint(
          painter: _Circles(colors.shade),
          size: Size.infinite,
        ),
      ),
      leading: leading,
      title: Text(title),
      actions: actions,
      actionsPadding: const EdgeInsetsDirectional.only(end: AppSpacing.xs),
    );
    if (compact) {
      return SizedBox(
        height: _height + MediaQuery.paddingOf(context).top,
        child: bar,
      );
    }
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(_gap, _gap, _gap, 0),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: fullWidth
                  ? double.infinity
                  : Breakpoints.contentMaxWidth - _gap * 2,
              maxHeight: _height,
            ),
            child: bar,
          ),
        ),
      ),
    );
  }
}

class _Circles extends CustomPainter {
  const _Circles(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color.withValues(alpha: 0.55);
    final big = math.min(size.width * 0.24, 92.0);
    canvas
      ..drawCircle(Offset(size.width - big * 0.65, 6), big, paint)
      ..drawCircle(Offset(big * 0.45, size.height + 8), big * 0.7, paint);
  }

  @override
  bool shouldRepaint(_Circles old) => old.color != color;
}
