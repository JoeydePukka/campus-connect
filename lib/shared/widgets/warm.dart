import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';

/// A page lightly tinted in the colour of its section, with two large, quiet
/// circles like those in the header. Words on it stay as readable as on the
/// plain page.
class WarmGround extends StatelessWidget {
  const WarmGround(this.section, {super.key, required this.child});
  final AppSection section;
  final Widget child;

  /// How much of the tint shows on the page, and in the circles.
  static const _page = 0.3;
  static const _circle = 0.65;

  static Color page(BuildContext context, AppSection section) =>
      _mix(context, section, _page);

  static Color _mix(BuildContext context, AppSection section, double amount) =>
      Color.lerp(
        Theme.of(context).colorScheme.surface,
        CampusColors.of(context).section(section).accent.tint,
        amount,
      )!;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: page(context, section),
    child: CustomPaint(
      painter: _Circles(
        _mix(context, section, _circle),
        Directionality.of(context),
      ),
      child: child,
    ),
  );
}

class _Circles extends CustomPainter {
  const _Circles(this.color, this.direction);
  final Color color;
  final TextDirection direction;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final radius = (size.shortestSide * 0.42).clamp(0.0, 220.0);
    double x(double fromStart) =>
        direction == TextDirection.ltr ? fromStart : size.width - fromStart;
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..drawCircle(
        Offset(x(size.width - radius * 0.2), size.height * 0.2),
        radius,
        paint,
      )
      ..drawCircle(
        Offset(x(radius * 0.15), size.height * 0.78),
        radius * 0.75,
        paint,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_Circles old) =>
      old.color != color || old.direction != direction;
}

/// What a page says when it has nothing to show, with a coloured picture made
/// of [icon] and two dots.
class WarmEmpty extends StatelessWidget {
  const WarmEmpty(this.section, {super.key, required this.icon, this.text});
  final AppSection section;
  final IconData icon;
  final String? text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final campus = CampusColors.of(context);
    final accent = campus.section(section).accent;
    Widget dot(double size, Color color) => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.xl,
          AppSpacing.lg,
          AppSpacing.xl,
          // Clear of the floating tab bar.
          AppSpacing.lg + MediaQuery.paddingOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.md,
          children: [
            SizedBox(
              width: 124,
              height: 108,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  dot(104, accent.tint),
                  Icon(icon, size: 46, color: accent.color),
                  PositionedDirectional(
                    top: 4,
                    end: 4,
                    child: dot(22, campus.bell.tint),
                  ),
                  PositionedDirectional(
                    bottom: 8,
                    start: 2,
                    child: dot(16, campus.plum.color),
                  ),
                ],
              ),
            ),
            if (text case final text?)
              Text(
                text,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge,
              ),
          ],
        ),
      ),
    );
  }
}
