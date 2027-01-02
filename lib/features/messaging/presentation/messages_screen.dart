import 'package:flutter/foundation.dart' show mergeSort;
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
import '../../groups/domain/groups_repository.dart';
import '../../groups/presentation/group_chat_view.dart';
import '../../groups/presentation/group_dialogs.dart';
import '../../groups/presentation/groups_providers.dart';
import '../../profile/presentation/person_picture.dart';
import '../domain/messaging_repository.dart';
import 'chat_receipts_providers.dart';
import 'chat_themes.dart';
import 'typing.dart';
import 'messaging_providers.dart';
import '../../../shared/widgets/app_header.dart';

/// Named chats, alias chats and groups in one list. One pane on phones, list and conversation side by side on wide screens.
class MessagesScreen extends ConsumerWidget {
  const MessagesScreen({
    super.key,
    this.conversationId,
    this.aliasChatId,
    this.groupId,
    this.groupSide,
  });
  final String? conversationId;
  final String? aliasChatId;
  final String? groupId;

  /// The side of the group to open on.
  final GroupSpace? groupSide;

  static const _lowScreen = 300.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final wide = Breakpoints.of(context) != ScreenSize.compact;
    final conversations = ref.watch(conversationsProvider);
    final aliasChats = ref.watch(aliasChatsProvider);
    // The other chats are shown also when groups cannot be read.
    final groups = ref.watch(groupChatsProvider);
    final invitations = ref.watch(groupInvitationsProvider).value ?? const [];
    final summaries = ref.watch(chatSummariesProvider).value ?? const {};
    final typing = ref.watch(typingProvider);
    void retry() {
      ref.invalidate(conversationsProvider);
      ref.invalidate(aliasChatsProvider);
      ref.invalidate(groupChatsProvider);
    }

    Conversation? selected;
    for (final c in conversations.value ?? const <Conversation>[]) {
      if (c.id == conversationId) selected = c;
    }
    final selectedAlias = aliasChats.value
        ?.where((c) => c.id == aliasChatId)
        .firstOrNull;
    final AsyncValue<(List<Conversation>, List<AliasChat>)> everything =
        conversations.hasValue &&
            aliasChats.hasValue &&
            (groups.hasValue || groups.hasError)
        ? AsyncData((conversations.value!, aliasChats.value!))
        : conversations.hasError
        ? AsyncError(conversations.error!, StackTrace.current)
        : aliasChats.hasError
        ? AsyncError(aliasChats.error!, StackTrace.current)
        : const AsyncLoading();

    final list = AsyncBody(
      value: everything,
      onRetry: retry,
      builder: (items) {
        final chats = groups.value ?? const [];
        if (items.$1.isEmpty &&
            items.$2.isEmpty &&
            chats.isEmpty &&
            invitations.isEmpty &&
            !groups.hasError) {
          return WarmEmpty(
            AppSection.messages,
            icon: Icons.forum_outlined,
            text: l.emptyConversations,
          );
        }
        // Requests to answer, chats still without a message, the others with the
        // latest first, and last what waits for someone else.
        (int, DateTime?) place(String id, {required bool toAnswer}) =>
            switch (summaries[id]) {
              _ when toAnswer => (0, null),
              null => (3, null),
              final s => (s.lastAt == null ? 1 : 2, s.lastAt),
            };
        final tiles = <((int, DateTime?), Widget)>[
          for (final group in invitations)
            ((0, null), GroupInvitationTile(group)),
          for (final chat in chats)
            (
              switch (chat.side(chat.latest).lastAt) {
                final at? => (2, at),
                null => (1, null),
              },
              GroupChatTile(chat, selected: wide && chat.id == groupId),
            ),
          for (final c in items.$2)
            (
              place(c.id, toAnswer: c.status == AliasChatStatus.incoming),
              AliasChatTile(
                c,
                summary: summaries[c.id],
                typing: typing.contains(c.id),
                selected: wide && c.id == aliasChatId,
              ),
            ),
          for (final c in items.$1)
            (
              place(
                c.id,
                toAnswer:
                    c.status == ConversationStatus.pending && !c.requestedByMe,
              ),
              ChatTile(
                summary: summaries[c.id],
                typing: typing.contains(c.id),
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
                    c.status == ConversationStatus.pending && !c.requestedByMe,
                status: c.status == ConversationStatus.pending
                    ? c.requestedByMe
                          ? l.requestPending(c.other.name)
                          : l.conversationRequest(c.other.name)
                    : null,
                onTap: () => context.go('/messages/${c.id}'),
              ),
            ),
        ];
        mergeSort(
          tiles,
          compare: (a, b) => switch ((a.$1, b.$1)) {
            ((2, final x?), (2, final y?)) => y.compareTo(x),
            ((final x, _), (final y, _)) => x.compareTo(y),
          },
        );
        return ListView(
          padding: pagePadding(context),
          children: [
            for (final (_, tile) in tiles) tile,
            if (groups.hasError && !groups.hasValue)
              ErrorState(error: groups.error!, onRetry: retry),
          ],
        );
      },
    );
    // On phones the open chat has its own header with a way back.
    final back = wide ? null : () => context.go('/messages');
    final chat = switch ((selected, conversationId ?? aliasChatId)) {
      _ when groupId != null => GroupPane(
        groupId!,
        key: ValueKey(groupId),
        side: groupSide,
        onBack: back,
      ),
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
                  actions: const [_AddButton()],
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
    if (selected != null || selectedAlias != null || groupId != null) {
      return Scaffold(body: WarmGround(AppSection.messages, child: chat));
    }
    return Scaffold(
      appBar: AppHeader(
        section: AppSection.messages,
        title: l.messagesTitle,
        leading: conversationId == null && aliasChatId == null
            ? null
            : BackButton(onPressed: () => context.go('/messages')),
        actions: const [_AddButton()],
      ),
      body: WarmGround(
        AppSection.messages,
        child: conversationId == null && aliasChatId == null ? list : chat,
      ),
    );
  }
}

class _AddButton extends ConsumerWidget {
  const _AddButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    return PopupMenuButton<VoidCallback>(
      tooltip: l.messagesAdd,
      icon: const Icon(Icons.add),
      onSelected: (action) => action(),
      itemBuilder: (_) => [
        PopupMenuItem(
          value: () => createGroup(context, ref),
          child: _AddOption(Icons.group_add_outlined, l.groupCreate),
        ),
        PopupMenuItem(
          value: () => context.go('/messages/groups'),
          child: _AddOption(Icons.search, l.groupsFind),
        ),
      ],
    );
  }
}

class _AddOption extends StatelessWidget {
  const _AddOption(this.icon, this.label);
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    spacing: AppSpacing.sm,
    children: [
      Icon(icon, size: 20),
      Flexible(child: Text(label)),
    ],
  );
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
          typing: ref.watch(typingProvider).contains(conversation.id),
          trailing: conversation.status == ConversationStatus.accepted
              ? ChatThemeButton(conversation.id)
              : null,
        ),
        Expanded(
          child: ChatThemeScope(
            ref.watch(chatThemeProvider(conversation.id)),
            child: ChatGround(child: _body(context, ref)),
          ),
        ),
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
    // Kept: the last call comes when the chat is already closed.
    final receipts = ref.read(backendProvider).receipts;
    final summary = ref.watch(chatSummariesProvider).value?[conversation.id];
    return ChatView(
      otherName: name,
      messages: chatLines(
        ref.watch(messagesProvider(conversation.id)),
        (m) => (
          id: m.id,
          content: m.content,
          sentAt: m.sentAt,
          mine: m.senderId == me,
          sender: null,
          replyTo: m.replyTo,
          photos: m.photos,
          voice: m.voice,
        ),
      ),
      onRetry: () => ref.invalidate(messagesProvider(conversation.id)),
      statusOf: summary?.statusOf,
      onRead: ref.read(backendProvider).receipts.markRead,
      onTyping: ({required typing}) =>
          receipts.setTyping(conversation.id, typing: typing),
      onSend: (text, photos, voice, replyTo) => ref
          .read(messagingRepositoryProvider)
          .sendMessage(
            conversation.id,
            text,
            photos: photos,
            voice: voice,
            replyTo: replyTo,
          ),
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
