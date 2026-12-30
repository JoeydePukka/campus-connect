import 'package:material_ui/material_ui.dart';

import '../../features/messaging/domain/chat_receipts.dart';
import '../../l10n/generated/app_localizations.dart';

/// One tick for sent, two for delivered, two on a filled shape for read, so
/// that read never differs by colour alone.
class MessageTicks extends StatelessWidget {
  const MessageTicks(
    this.status, {
    super.key,
    required this.color,
    required this.readColor,
    required this.onRead,
  });

  final MessageStatus status;
  final Color color;

  /// The filled shape, and the ticks on it.
  final Color readColor;
  final Color onRead;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final read = status == MessageStatus.read;
    final icon = Icon(
      status == MessageStatus.sent ? Icons.check : Icons.done_all,
      size: read ? 12 : 15,
      color: read ? onRead : color,
      semanticLabel: switch (status) {
        MessageStatus.sent => l.messageSent,
        MessageStatus.delivered => l.messageDelivered,
        MessageStatus.read => l.messageRead,
      },
    );
    if (!read) return icon;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
      decoration: ShapeDecoration(
        color: readColor,
        shape: const StadiumBorder(),
      ),
      child: icon,
    );
  }
}
