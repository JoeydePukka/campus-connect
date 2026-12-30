import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';

/// Press and hold a post or comment to reply to it or copy its text. An extra
/// way in: Reply is always on screen as a button too.
class HoldMenu extends StatelessWidget {
  const HoldMenu({
    super.key,
    required this.text,
    required this.onReply,
    required this.child,
  });

  final String text;
  final VoidCallback? onReply;
  final Widget child;

  /// Holding selects text on a phone, so there the text gives way to this menu,
  /// which offers copying instead. With a mouse, text stays selectable.
  static bool get replacesSelection =>
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;

  Future<void> _open(BuildContext context) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final action = await showModalBottomSheet<VoidCallback>(
      context: context,
      useRootNavigator: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (onReply case final reply?)
              ListTile(
                leading: const Icon(Icons.reply),
                title: Text(l.reply),
                onTap: () => Navigator.pop(context, reply),
              ),
            if (text.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.copy),
                title: Text(l.copyText),
                onTap: () => Navigator.pop(context, () async {
                  await Clipboard.setData(ClipboardData(text: text));
                  messenger.showSnackBar(SnackBar(content: Text(l.textCopied)));
                }),
              ),
          ],
        ),
      ),
    );
    action?.call();
  }

  @override
  Widget build(BuildContext context) => replacesSelection
      ? GestureDetector(
          behavior: HitTestBehavior.opaque,
          onLongPress: () => _open(context),
          child: child,
        )
      : child;
}
