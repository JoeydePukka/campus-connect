import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../features/translation/presentation/translatable_text.dart';
import '../../l10n/generated/app_localizations.dart';
import '../models/content.dart';
import 'common.dart';
import 'composer.dart';

/// One message as shown on screen, whether from a named or an alias chat.
typedef ChatLine = ({
  String id,
  UserContent content,
  DateTime sentAt,
  bool mine,
});

/// Messages, newest at the bottom, and a composer unless [onSend] is null.
class ChatView extends StatelessWidget {
  const ChatView({
    super.key,
    required this.messages,
    required this.onRetry,
    required this.onSend,
  });

  final AsyncValue<List<ChatLine>> messages;
  final VoidCallback onRetry;
  final Future<void> Function(String text)? onSend;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Column(
      children: [
        Expanded(
          child: AsyncBody(
            value: messages,
            onRetry: onRetry,
            builder: (messages) => messages.isEmpty
                ? SingleChildScrollView(
                    child: EmptyState(
                      icon: Icons.waving_hand_outlined,
                      text: l.emptyMessages,
                    ),
                  )
                : ListView.builder(
                    reverse: true,
                    padding: const EdgeInsets.all(AppSpacing.md),
                    itemCount: messages.length,
                    itemBuilder: (context, i) {
                      final line = messages[messages.length - 1 - i];
                      return _Bubble(line, key: ValueKey(line.id));
                    },
                  ),
          ),
        ),
        if (onSend case final send?)
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Composer(
                hint: l.messageHint,
                sendLabel: l.send,
                maxLength: 2000,
                onSend: (text, _) => send(text),
              ),
            ),
          ),
      ],
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble(this.line, {super.key});
  final ChatLine line;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final mine = line.mine;
    return Align(
      alignment: mine
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Container(
          margin: const EdgeInsets.only(bottom: AppSpacing.sm),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: mine ? scheme.primaryContainer : scheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(AppSpacing.radius),
          ),
          child: IntrinsicWidth(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Your own words need no translating.
                if (mine)
                  SelectableText(
                    line.content.text,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: scheme.onPrimaryContainer,
                    ),
                  )
                else
                  TranslatableText(line.content),
                Text(
                  formatTimestamp(context, line.sentAt),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: mine
                        ? scheme.onPrimaryContainer
                        : scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
