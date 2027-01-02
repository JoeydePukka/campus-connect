import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../backend/backend_providers.dart';
import '../../../core/text/text_language.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/chat_tile.dart';
import '../../../shared/widgets/chat_view.dart';
import '../../../shared/widgets/warm.dart';
import '../../../shared/widgets/common.dart';
import '../../friends/presentation/friends_providers.dart';
import '../../friends/presentation/person_sheet.dart';
import '../../messaging/domain/chat_receipts.dart';
import '../../messaging/presentation/chat_receipts_providers.dart';
import '../../messaging/presentation/chat_themes.dart';
import '../../messaging/presentation/typing.dart';
import '../../safety/presentation/safety_menu.dart';
import '../domain/alias_chats_repository.dart';
import 'alias_chats_providers.dart';

/// "USX0" and the start of the discussion, so the reader knows who this is.
class AliasChatTile extends StatelessWidget {
  const AliasChatTile(
    this.chat, {
    super.key,
    this.summary,
    this.selected = false,
    this.typing = false,
  });
  final AliasChat chat;
  final ChatSummary? summary;
  final bool selected;
  final bool typing;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final status = switch (chat.status) {
      AliasChatStatus.incoming => l.conversationRequest(chat.alias),
      AliasChatStatus.outgoing => l.requestPending(chat.alias),
      AliasChatStatus.ended => l.chatEnded,
      AliasChatStatus.open => null,
    };
    return ChatTile(
      selected: selected,
      accent: CampusColors.of(context).section(AppSection.anonymous).accent,
      avatar: const _AliasAvatar(),
      title: [chat.alias, ?chat.friend?.name].join(' · '),
      details: [_ThreadStart(chat)],
      summary: summary,
      typing: typing,
      status: status,
      waitingForMe: chat.status == AliasChatStatus.incoming,
      onTap: () => context.go('/messages/alias/${chat.id}'),
    );
  }
}

class _AliasAvatar extends StatelessWidget {
  const _AliasAvatar();

  @override
  Widget build(BuildContext context) => const CircleAvatar(
    backgroundColor: AppColors.violetDeep,
    foregroundColor: Colors.white,
    child: Icon(Icons.theater_comedy_outlined, size: 20),
  );
}

class _ThreadStart extends StatelessWidget {
  const _ThreadStart(this.chat);
  final AliasChat chat;

  @override
  Widget build(BuildContext context) => Text(
    chat.threadDeleted
        ? AppLocalizations.of(context).discussionDeleted
        : contentPreview(AppLocalizations.of(context), chat.threadStart),
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    textDirection: contentDirection(chat.threadStart),
  );
}

class AliasChatView extends ConsumerWidget {
  const AliasChatView(this.chat, {super.key, this.onBack});
  final AliasChat chat;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final repository = ref.read(aliasChatsRepositoryProvider);
    // Kept: the last call comes when the chat is already closed.
    final receipts = ref.read(backendProvider).receipts;

    Future<bool> act(Future<void> Function() action) async {
      final worked = await runAction(context, action);
      // Also after a failure: the other student may have ended the chat.
      if (context.mounted) ref.invalidate(aliasChatsProvider);
      return worked;
    }

    final open = chat.status == AliasChatStatus.open;
    final scheme = Theme.of(context).colorScheme;
    final header = ChatHeader(
      avatar: const _AliasAvatar(),
      title: [chat.alias, ?chat.friend?.name].join(' · '),
      subtitle: l.youAreAlias(chat.myAlias),
      typing: ref.watch(typingProvider).contains(chat.id),
      onBack: onBack,
      trailing: open
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [ChatThemeButton(chat.id), _Menu(chat, act)],
            )
          : null,
      children: [
        // Where the two met.
        InkWell(
          onTap: () => context.go('/anonymous/${chat.threadId}'),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            child: Row(
              spacing: AppSpacing.sm,
              children: [
                Icon(Icons.forum_outlined, size: 18, color: scheme.secondary),
                Expanded(child: _ThreadStart(chat)),
                const Icon(Icons.chevron_right, size: 18),
              ],
            ),
          ),
        ),
        if (open) _CloseFriendBar(chat, act),
      ],
    );

    final body = switch (chat.status) {
      AliasChatStatus.outgoing => _Notice(
        icon: Icons.hourglass_empty,
        text: l.requestPending(chat.alias),
        actions: [
          OutlinedButton(
            onPressed: () async {
              if (await act(() => repository.cancelRequest(chat.id)) &&
                  context.mounted) {
                context.go('/messages');
              }
            },
            child: Text(l.cancelRequest),
          ),
        ],
      ),
      AliasChatStatus.incoming => _Notice(
        icon: Icons.chat_outlined,
        text:
            '${l.conversationRequest(chat.alias)}\n'
            '${l.aliasSheetInfo(chat.alias)}',
        actions: [
          FilledButton(
            onPressed: () =>
                act(() => repository.answerRequest(chat.id, accept: true)),
            child: Text(l.accept),
          ),
          OutlinedButton(
            onPressed: () async {
              if (await act(
                    () => repository.answerRequest(chat.id, accept: false),
                  ) &&
                  context.mounted) {
                context.go('/messages');
              }
            },
            child: Text(l.decline),
          ),
        ],
      ),
      AliasChatStatus.open || AliasChatStatus.ended => ChatView(
        anonymous: true,
        otherName: chat.alias,
        messages: chatLines(
          ref.watch(aliasMessagesProvider(chat.id)),
          (m) => (
            id: m.id,
            content: m.content,
            sentAt: m.sentAt,
            mine: m.mine,
            sender: null,
            replyTo: m.replyTo,
            photos: m.photos,
            voice: m.voice,
          ),
        ),
        onRetry: () => ref.invalidate(aliasMessagesProvider(chat.id)),
        statusOf: ref.watch(chatSummariesProvider).value?[chat.id]?.statusOf,
        onRead: ref.read(backendProvider).receipts.markRead,
        onTyping: chat.status == AliasChatStatus.ended
            ? null
            : ({required typing}) =>
                  receipts.setTyping(chat.id, typing: typing),
        onSend: chat.status == AliasChatStatus.ended
            ? null
            : (text, photos, voice, replyTo) async {
                try {
                  await repository.sendMessage(
                    chat.id,
                    text,
                    photos: photos,
                    voice: voice,
                    replyTo: replyTo,
                  );
                } catch (_) {
                  // The other student may have ended the chat.
                  if (context.mounted) ref.invalidate(aliasChatsProvider);
                  rethrow;
                }
                if (context.mounted) {
                  ref.invalidate(aliasMessagesProvider(chat.id));
                }
              },
      ),
    };

    return LayoutBuilder(
      builder: (context, constraints) => Column(
        children: [
          // Leaves room to read and write on small screens and above a keyboard.
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: constraints.maxHeight * 0.45,
            ),
            child: SingleChildScrollView(child: header),
          ),
          Expanded(
            child: ChatThemeScope(
              ref.watch(chatThemeProvider(chat.id)),
              child: ChatGround(child: body),
            ),
          ),
          if (chat.status == AliasChatStatus.ended)
            SafeArea(
              top: false,
              minimum: const EdgeInsets.all(AppSpacing.md),
              child: Text(l.chatEnded),
            ),
        ],
      ),
    );
  }
}

typedef _Act = Future<bool> Function(Future<void> Function() action);

Future<bool> _confirm(
  BuildContext context, {
  required String title,
  required String text,
  required String button,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(text),
        scrollable: true,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(AppLocalizations.of(context).cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(button),
          ),
        ],
      ),
    ) ??
    false;

/// The second step. Always explains that names will be shown before asking.
class _CloseFriendBar extends ConsumerWidget {
  const _CloseFriendBar(this.chat, this.act);
  final AliasChat chat;
  final _Act act;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final repository = ref.read(aliasChatsRepositoryProvider);

    Future<void> ask() async {
      if (!await _confirm(
        context,
        title: l.addFriend,
        text: l.closeFriendExplain(chat.alias),
        button: l.addFriend,
      )) {
        return;
      }
      await act(() => repository.askCloseFriend(chat.id));
      if (context.mounted) ref.invalidate(friendsProvider);
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Wrap(
        spacing: AppSpacing.sm,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: switch (chat.close) {
          CloseFriendState.none => [
            TextButton.icon(
              onPressed: ask,
              icon: const Icon(Icons.group_add_outlined, size: 18),
              label: Text(l.addFriend),
            ),
          ],
          CloseFriendState.askedByMe => [Text(l.closeFriendAsked(chat.alias))],
          CloseFriendState.askedByThem => [
            Text(l.closeFriendRequest(chat.alias)),
            TextButton(onPressed: ask, child: Text(l.accept)),
            TextButton(
              onPressed: () =>
                  act(() => repository.dismissCloseFriend(chat.id)),
              child: Text(l.notNow),
            ),
          ],
          CloseFriendState.friends => [
            NameLink(
              l.aliasRevealed(chat.alias, chat.friend!.name),
              onTap: () => showPersonSheet(context, ref, chat.friend!),
            ),
          ],
        },
      ),
    );
  }
}

class _Menu extends ConsumerWidget {
  const _Menu(this.chat, this.act);
  final AliasChat chat;
  final _Act act;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final received = ref
        .watch(aliasMessagesProvider(chat.id))
        .value
        ?.where((m) => !m.mine)
        .lastOrNull;
    return PopupMenuButton<VoidCallback>(
      tooltip: l.more,
      icon: const Icon(Icons.more_horiz),
      onSelected: (action) => action(),
      itemBuilder: (_) => [
        // Reports the latest message the other student sent.
        if (received != null)
          PopupMenuItem(
            value: () => reportContent(context, ref, received.content.ref),
            child: Text(l.report),
          ),
        PopupMenuItem(value: () => _end(context, ref), child: Text(l.endChat)),
      ],
    );
  }

  Future<void> _end(BuildContext context, WidgetRef ref) async {
    final l = AppLocalizations.of(context);
    final repository = ref.read(aliasChatsRepositoryProvider);
    if (!await _confirm(
      context,
      title: l.endChat,
      text: l.endChatExplain(chat.alias),
      button: l.endChat,
    )) {
      return;
    }
    if (await act(() => repository.endChat(chat.id)) && context.mounted) {
      context.go('/messages');
    }
  }
}

class _Notice extends StatelessWidget {
  const _Notice({
    required this.icon,
    required this.text,
    required this.actions,
  });
  final IconData icon;
  final String text;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: SingleChildScrollView(
      child: Column(
        children: [
          WarmEmpty(AppSection.anonymous, icon: icon, text: text),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            alignment: WrapAlignment.center,
            children: actions,
          ),
          const SizedBox(height: AppSpacing.md),
        ],
      ),
    ),
  );
}
