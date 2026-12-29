import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../backend/backend_providers.dart';
import '../../../core/responsive/breakpoints.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/common.dart';
import '../../../shared/widgets/composer.dart';
import '../../translation/presentation/translatable_text.dart';
import '../domain/messaging_repository.dart';
import 'messaging_providers.dart';

/// One pane on phones, list and conversation side by side on wide screens.
class MessagesScreen extends ConsumerWidget {
  const MessagesScreen({super.key, this.conversationId});
  final String? conversationId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final wide = Breakpoints.of(context) != ScreenSize.compact;
    final conversations = ref.watch(conversationsProvider);
    void retry() => ref.invalidate(conversationsProvider);

    Conversation? selected;
    for (final c in conversations.value ?? const <Conversation>[]) {
      if (c.id == conversationId) selected = c;
    }

    final list = AsyncBody(
      value: conversations,
      onRetry: retry,
      builder: (items) => items.isEmpty
          ? EmptyState(icon: Icons.chat_outlined, text: l.emptyConversations)
          : ListView(
              children: [
                for (final c in items)
                  ListTile(
                    selected: wide && c.id == conversationId,
                    leading: PersonAvatar(c.other.name),
                    title: Text(c.other.name, overflow: TextOverflow.ellipsis),
                    subtitle: c.status == ConversationStatus.pending
                        ? Text(
                            c.requestedByMe
                                ? l.requestPending(c.other.name)
                                : l.conversationRequest(c.other.name),
                          )
                        : null,
                    onTap: () => context.go('/messages/${c.id}'),
                  ),
              ],
            ),
    );
    final chat = switch ((selected, conversationId)) {
      (final c?, _) => _Chat(c, key: ValueKey(c.id)),
      (null, null) => EmptyState(
        icon: Icons.chat_outlined,
        text: l.selectConversation,
      ),
      _ => AsyncBody(
        value: conversations,
        onRetry: retry,
        builder: (_) => EmptyState(icon: Icons.search_off, text: l.notFound),
      ),
    };

    if (wide) {
      return Scaffold(
        appBar: AppBar(title: Text(l.messagesTitle)),
        body: Row(
          children: [
            SizedBox(width: 280, child: list),
            const VerticalDivider(width: 1),
            Expanded(child: chat),
          ],
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(
          conversationId == null
              ? l.messagesTitle
              : selected?.other.name ?? l.messagesTitle,
        ),
        leading: conversationId == null
            ? null
            : BackButton(onPressed: () => context.go('/messages')),
      ),
      body: conversationId == null ? list : chat,
    );
  }
}

class _Chat extends ConsumerWidget {
  const _Chat(this.conversation, {super.key});
  final Conversation conversation;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final name = conversation.other.name;
    if (conversation.status == ConversationStatus.pending) {
      return conversation.requestedByMe
          ? EmptyState(
              icon: Icons.hourglass_empty,
              text: l.requestPending(name),
            )
          : Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: AppSpacing.md,
                  children: [
                    Text(
                      l.conversationRequest(name),
                      textAlign: TextAlign.center,
                    ),
                    FilledButton(
                      onPressed: () => _accept(context, ref),
                      child: Text(l.accept),
                    ),
                  ],
                ),
              ),
            );
    }
    final me = ref.watch(currentUserIdProvider);
    return Column(
      children: [
        Expanded(
          child: AsyncBody(
            value: ref.watch(messagesProvider(conversation.id)),
            onRetry: () => ref.invalidate(messagesProvider(conversation.id)),
            builder: (messages) => messages.isEmpty
                ? EmptyState(
                    icon: Icons.waving_hand_outlined,
                    text: l.emptyMessages,
                  )
                : ListView.builder(
                    reverse: true,
                    padding: const EdgeInsets.all(AppSpacing.md),
                    itemCount: messages.length,
                    itemBuilder: (context, i) {
                      final message = messages[messages.length - 1 - i];
                      return _Bubble(
                        key: ValueKey(message.id),
                        message,
                        mine: message.senderId == me,
                      );
                    },
                  ),
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Composer(
              hint: l.messageHint,
              sendLabel: l.send,
              maxLength: 2000,
              onSend: (text) => ref
                  .read(messagingRepositoryProvider)
                  .sendMessage(conversation.id, text),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _accept(BuildContext context, WidgetRef ref) async {
    final repository = ref.read(messagingRepositoryProvider);
    if (await runAction(
      context,
      () => repository.acceptConversation(conversation.id),
    )) {
      ref.invalidate(conversationsProvider);
    }
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble(this.message, {super.key, required this.mine});
  final ChatMessage message;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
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
                    message.content.text,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: scheme.onPrimaryContainer,
                    ),
                  )
                else
                  TranslatableText(message.content),
                Text(
                  formatTimestamp(context, message.sentAt),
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
