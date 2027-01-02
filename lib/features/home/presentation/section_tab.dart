import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';

enum TabStyle {
  /// On phones: only the chosen tab shows its name.
  bar,

  /// On tablets: the name below the icon.
  rail,

  /// On desktop: the name beside the icon.
  side,
}

/// One of the app's five sections, in that section's colour.
class SectionTab extends StatelessWidget {
  const SectionTab({
    super.key,
    required this.section,
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.selected,
    required this.style,
    required this.onTap,
    this.showName = true,
  });

  final AppSection section;
  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final bool selected;
  final TabStyle style;
  final VoidCallback onTap;

  /// In the bar, whether the chosen tab has room for its name.
  final bool showName;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = CampusColors.of(context).section(section);
    final named = style != TabStyle.bar || (selected && showName);
    final iconBox = Icon(
      selected ? selectedIcon : icon,
      size: 23,
      color: selected ? colors.foreground : colors.accent.color,
      // Said aloud where the name is not shown.
      semanticLabel: named ? null : label,
    );
    final fill = selected ? colors.background : colors.accent.tint;
    final words = theme.textTheme.labelLarge?.copyWith(
      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
      color: selected && style != TabStyle.rail
          ? colors.foreground
          : theme.colorScheme.onSurface,
    );
    final round = BorderRadius.circular(24);

    final tab = switch (style) {
      TabStyle.bar => AnimatedContainer(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 180),
        height: 48,
        constraints: const BoxConstraints(minWidth: 48),
        padding: EdgeInsets.symmetric(horizontal: named ? 16 : 0),
        decoration: BoxDecoration(color: fill, borderRadius: round),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: AppSpacing.sm,
          children: [
            iconBox,
            if (named)
              // Shrinks a long name on a narrow phone instead of cutting it.
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(label, maxLines: 1, style: words),
                ),
              ),
          ],
        ),
      ),
      TabStyle.rail => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          spacing: 3,
          children: [
            Container(
              width: selected ? 60 : 44,
              height: 44,
              decoration: BoxDecoration(color: fill, borderRadius: round),
              child: iconBox,
            ),
            Text(
              label,
              maxLines: 2,
              textAlign: TextAlign.center,
              style: words?.copyWith(fontSize: 12),
            ),
          ],
        ),
      ),
      TabStyle.side => Container(
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsetsDirectional.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: selected ? fill : null,
          borderRadius: BorderRadius.circular(26),
        ),
        child: Row(
          spacing: 12,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(color: fill, shape: BoxShape.circle),
              child: iconBox,
            ),
            Expanded(child: Text(label, style: words)),
          ],
        ),
      ),
    };

    final button = MergeSemantics(
      child: Semantics(
        button: true,
        selected: selected,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(onTap: onTap, borderRadius: round, child: tab),
        ),
      ),
    );
    return named
        ? button
        : Tooltip(message: label, excludeFromSemantics: true, child: button);
  }
}
