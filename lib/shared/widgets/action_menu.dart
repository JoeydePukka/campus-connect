import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import 'hold_menu.dart';

/// One choice in a menu about a post, comment or message.
class MenuAction {
  const MenuAction(
    this.icon,
    this.label,
    this.run, {
    this.note,
    this.destructive = false,
  });

  final IconData icon;
  final String label;

  /// Null shows the action as unavailable; [note] can say why.
  final VoidCallback? run;
  final String? note;
  final bool destructive;
}

/// A sheet on phones, where thumbs reach it, and a menu below [context]
/// elsewhere. Runs the chosen action once it has closed.
Future<void> showActions(BuildContext context, List<MenuAction> actions) async {
  final error = Theme.of(context).colorScheme.error;

  Widget label(BuildContext context, MenuAction a) =>
      Text(a.label, style: a.destructive ? TextStyle(color: error) : null);

  if (HoldMenu.replacesSelection) {
    final chosen = await showModalBottomSheet<VoidCallback>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final a in actions)
                ListTile(
                  enabled: a.run != null,
                  leading: Icon(a.icon, color: a.destructive ? error : null),
                  title: label(context, a),
                  subtitle: a.note == null ? null : Text(a.note!),
                  onTap: () => Navigator.pop(context, a.run),
                ),
            ],
          ),
        ),
      ),
    );
    if (context.mounted) chosen?.call();
    return;
  }

  final box = context.findRenderObject()! as RenderBox;
  final overlay =
      Navigator.of(
            context,
            rootNavigator: true,
          ).overlay!.context.findRenderObject()!
          as RenderBox;
  final at = box.localToGlobal(Offset.zero, ancestor: overlay) & box.size;
  final chosen = await showMenu<VoidCallback>(
    context: context,
    useRootNavigator: true,
    position: RelativeRect.fromRect(
      Rect.fromLTWH(at.left, at.bottom, at.width, 0),
      Offset.zero & overlay.size,
    ),
    items: [
      for (final a in actions)
        PopupMenuItem(
          value: a.run,
          enabled: a.run != null,
          child: Row(
            spacing: AppSpacing.sm,
            children: [
              Icon(a.icon, size: 20, color: a.destructive ? error : null),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    label(context, a),
                    if (a.note case final note?)
                      Text(note, style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
            ],
          ),
        ),
    ],
  );
  if (context.mounted) chosen?.call();
}
