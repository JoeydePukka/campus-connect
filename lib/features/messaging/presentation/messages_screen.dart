import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../backend/backend_providers.dart';
import '../../../core/responsive/breakpoints.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/common.dart';
import '../../../shared/widgets/chat_tile.dart';
import '../../../shared/widgets/chat_view.dart';
import '../../../shared/widgets/warm.dart';
import '../../alias_chats/domain/alias_chats_repository.dart';
import '../../alias_chats/presentation/alias_chat_view.dart';
import '../../alias_chats/presentation/alias_chats_providers.dart';
import '../../profile/presentation/person_picture.dart';
import '../domain/messaging_repository.dart';
import 'messaging_providers.dart';
import '../../../shared/widgets/app_header.dart';

/// Named chats and alias chats in one list. One pane on phones, list and conversation side by side on wide screens.
class MessagesScreen extends ConsumerWidget {
  const MessagesScreen({super.key, this.conversationId, this.aliasChatId});
  final String? conversationId;
  final String? aliasChatId;

  static const _lowScreen = 300.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final wide = Breakpoints.of(context) != ScreenSize.compact;
    final conversations = ref.watch(conversationsProvider);
    final aliasChats = ref.watch(aliasChatsProvider);
    void retry() {
      ref.invalidate(conversationsProvider);
      ref.invalidate(aliasChatsProvider);
    }

    Conversation? selected;
    for (final c in conversations.value ?? const <Conversation>[]) {
      if (c.id == conversationId) selected = c;
    }
    final selectedAlias = aliasChats.value
        ?.where((c) => c.id == aliasChatId)
        .firstOrNull;
    final AsyncValue<(List<Conversation>, List<AliasChat>)> everything =
        conversations.hasValue && aliasChats.hasValue
        ? AsyncData((conversations.value!, aliasChats.value!))
        : conversations.hasError
        ? AsyncError(conversations.error!, StackTrace.current)
        : aliasChats.hasError
        ? AsyncError(aliasChats.error!, StackTrace.current)
        : const AsyncLoading();

    final list = AsyncBody(
      value: everything,
      onRetry: retry,
      builder: (items) => items.$1.isEmpty && items.$2.isEmpty
          ? WarmEmpty(
              AppSection.messages,
              icon: Icons.forum_outlined,
              text: l.emptyConversations,
            )
          : ListView(
              padding: pagePadding(context),
              children: [
                for (final c in items.$2)
                  AliasChatTile(c, selected: wide && c.id == aliasChatId),
                for (final c in items.$1)
                  ChatTile(
                    selected: wide && c.id == conversationId,
                    accent: CampusColors.of(context)
                        .section(AppSection.messages)
                        .accent,
                    avatar: PersonPicture(c.other),
                    title: c.other.name,
                    details: [
                      if (c.other.username case final username?)
                        Text(
                          atUsername(username),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                    waitingForMe:
                        c.status == ConversationStatus.pending &&
                        !c.requestedByMe,
                    status: c.status == ConversationStatus.pending
                        ? c.requestedByMe
                              ? l.requestPending(c.other.name)
                              : l.conversationRequest(c.other.name)
                        : null,
                    onTap: () => context.go('/messages/${c.id}'),
                  ),
              ],
            ),
    );
    // On phones the open chat has its own header with a way back.
    final back = wide ? null : () => context.go('/messages');
    final chat = switch ((selected, conversationId ?? aliasChatId)) {
      _ when selectedAlias != null => AliasChatView(
        selectedAlias,
        key: ValueKey(selectedAlias.id),
        onBack: back,
      ),
      (final c?, _) => _Chat(c, key: ValueKey(c.id), onBack: back),
      (null, null) => WarmEmpty(
        AppSection.messages,
        icon: Icons.forum_outlined,
        text: l.selectConversation,
      ),
      _ => AsyncBody(
        value: everything,
        onRetry: retry,
        builder: (_) => EmptyState(icon: Icons.search_off, text: l.notFound),
      ),
    };

    if (wide) {
      return LayoutBuilder(
        builder: (context, space) => Scaffold(
          // A phone held sideways has no room for it above the keyboard.
          appBar: space.maxHeight < _lowScreen
              ? null
              : AppHeader(
                  section: AppSection.messages,
                  title: l.messagesTitle,
                  fullWidth: true,
                ),
          body: WarmGround(
            AppSection.messages,
            child: Row(
              children: [
                SizedBox(width: 300, child: list),
                const VerticalDivider(width: 1),
                Expanded(child: chat),
              ],
            ),
          ),
        ),
      );
    }
    if (selected != null || selectedAlias != null) {
      return Scaffold(body: WarmGround(AppSection.messages, child: chat));
    }
    return Scaffold(
      appBar: AppHeader(
        section: AppSection.messages,
        title: l.messagesTitle,
        leading: conversationId == null && aliasChatId == null
            ? null
            : BackButton(onPressed: () => context.go('/messages')),
      ),
      body: WarmGround(
        AppSection.messages,
        child: conversationId == null && aliasChatId == null ? list : chat,
      ),
    );
  }
}

class _Chat extends ConsumerWidget {
  const _Chat(this.conversation, {super.key, this.onBack});
  final Conversation conversation;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = conversation.other.name;
    return Column(
      children: [
        ChatHeader(
          avatar: PersonPicture(conversation.other),
          title: name,
          subtitle: switch (conversation.other.username) {
            final username? => atUsername(username),
            null => null,
          },
          onBack: onBack,
        ),
        Expanded(child: _body(context, ref)),
      ],
    );
  }

  Widget _body(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final name = conversation.other.name;
    if (conversation.status == ConversationStatus.pending) {
      return conversation.requestedByMe
          ? WarmEmpty(
              AppSection.messages,
              icon: Icons.hourglass_empty,
              text: l.requestPending(name),
            )
          : Center(
              child: SingleChildScrollView(
                padding:
                    const EdgeInsets.symmetric(horizontal: AppSpacing.xl) +
                    EdgeInsets.only(
                      bottom:
                          AppSpacing.lg + MediaQuery.paddingOf(context).bottom,
                    ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: AppSpacing.md,
                  children: [
                    const WarmEmpty(
                      AppSection.messages,
                      icon: Icons.waving_hand_outlined,
                    ),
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
    return ChatView(
      otherName: name,
      messages: chatLines(
        ref.watch(messagesProvider(conversation.id)),
        (m) => (
          id: m.id,
          content: m.content,
          sentAt: m.sentAt,
          mine: m.senderId == me,
          replyTo: m.replyTo,
        ),
      ),
      onRetry: () => ref.invalidate(messagesProvider(conversation.id)),
      onSend: (text, replyTo) => ref
          .read(messagingRepositoryProvider)
          .sendMessage(conversation.id, text, replyTo: replyTo),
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
