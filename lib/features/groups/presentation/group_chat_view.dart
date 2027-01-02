import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../backend/backend_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/models/content.dart';
import '../../../shared/widgets/chat_tile.dart';
import '../../../shared/widgets/chat_view.dart';
import '../../../shared/widgets/common.dart';
import '../../../shared/widgets/composer.dart';
import '../../../shared/widgets/warm.dart';
import '../../messaging/domain/chat_receipts.dart';
import '../../safety/presentation/safety_menu.dart';
import '../domain/group_chats.dart';
import '../domain/groups_repository.dart';
import 'group_content.dart';
import 'group_dialogs.dart';
import 'group_sides.dart';
import 'groups_providers.dart';

/// A group in the list of chats, with the latest message of both sides.
class GroupChatTile extends StatelessWidget {
  const GroupChatTile(this.chat, {super.key, this.selected = false});
  final GroupChat chat;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final space = chat.latest;
    final side = chat.side(space);
    // The same words for every anonymous message: who glances at the phone must
    // not learn that the reader wrote it, or under which alias.
    final writer = switch (space) {
      GroupSpace.anonymous => l.navAnonymous,
      _ when side.lastMine => l.you,
      _ => side.lastName ?? '',
    };
    return ChatTile(
      avatar: GroupPicture(restricted: chat.restricted),
      title: chat.name,
      accent: CampusColors.of(context).plum,
      selected: selected,
      muted: chat.muted,
      summary: ChatSummary(
        chatId: chat.id,
        lastText: switch (side.lastText) {
          final text? =>
            '$writer: '
                '${contentPreview(l, text, hasVoice: side.lastVoice)}',
          null => null,
        },
        lastAt: side.lastAt,
        unread: chat.unread,
      ),
      // To what is new.
      onTap: () => context.go(
        '/messages/group/${chat.id}'
        '${chat.side(space).unread > 0 ? '?side=${space.name}' : ''}',
      ),
    );
  }
}

/// An invitation to a group in the list of chats.
class GroupInvitationTile extends StatelessWidget {
  const GroupInvitationTile(this.group, {super.key});
  final Group group;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ChatTile(
      avatar: GroupPicture(restricted: group.restricted),
      title: group.name,
      accent: CampusColors.of(context).plum,
      waitingForMe: true,
      status: switch (group.invitedBy) {
        final by? => l.groupInvitedBy(atUsername(by)),
        null => l.groupInvitations,
      },
      onTap: () => context.go('/messages/group/${group.id}'),
    );
  }
}

/// One group: the chat for members, and for others what it is and how to join.
class GroupPane extends ConsumerWidget {
  const GroupPane(this.id, {super.key, this.side, this.onBack});
  final String id;

  /// The side to open on.
  final GroupSpace? side;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(groupProvider(id));
    final group = value.value;
    if (group?.role != null) {
      return GroupChatView(group!, side: side, onBack: onBack);
    }
    return Column(
      children: [
        ChatHeader(
          avatar: GroupPicture(restricted: group?.restricted ?? false),
          title: group?.name ?? '',
          onBack: onBack,
        ),
        Expanded(
          child: AsyncBody(
            value: value,
            onRetry: () => ref.invalidate(groupProvider(id)),
            builder: (group) => _door(context, ref, group),
          ),
        ),
      ],
    );
  }

  Widget _door(BuildContext context, WidgetRef ref, Group group) {
    final l = AppLocalizations.of(context);
    void refresh() {
      ref.invalidate(groupProvider(id));
      ref.invalidate(groupInvitationsProvider);
      ref.invalidate(groupChatsProvider);
      ref.invalidate(discoverProvider);
    }

    final repository = ref.read(groupsRepositoryProvider);
    return ContentWidth(
      child: ListView(
        padding: pagePadding(context),
        children: [
          Text(group.name, style: Theme.of(context).textTheme.headlineSmall),
          Text(
            [
              group.restricted ? l.groupRestricted : l.groupPublic,
              l.groupMemberCount(group.members),
              if (group.invitedBy case final by?)
                l.groupInvitedBy(atUsername(by)),
            ].join(' · '),
          ),
          if (group.description.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.md),
              child: GroupText(group.description),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
            child: Text(l.groupJoinExplained),
          ),
          FilledButton(
            onPressed: () async {
              if (await runAction(context, () => repository.join(id)) &&
                  context.mounted) {
                refresh();
              }
            },
            child: Text(group.invited ? l.accept : l.groupJoin),
          ),
          if (group.invited)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: OutlinedButton(
                onPressed: () async {
                  if (await runAction(
                        context,
                        () => repository.declineInvitation(id),
                      ) &&
                      context.mounted) {
                    context.go('/messages');
                    refresh();
                  }
                },
                child: Text(l.decline),
              ),
            ),
        ],
      ),
    );
  }
}

class GroupChatView extends ConsumerStatefulWidget {
  const GroupChatView(this.group, {super.key, this.side, this.onBack});
  final Group group;
  final GroupSpace? side;
  final VoidCallback? onBack;

  @override
  ConsumerState<GroupChatView> createState() => _GroupChatViewState();
}

class _GroupChatViewState extends ConsumerState<GroupChatView> {
  late GroupSpace _space = widget.side ?? GroupSpace.official;

  /// One for each side: what was written for one must never end up on the other.
  final _drafts = {
    for (final space in GroupSpace.values) space: ComposerDraft(),
  };
  String get _id => widget.group.id;

  @override
  void didUpdateWidget(GroupChatView old) {
    super.didUpdateWidget(old);
    // A notification led here while the chat was open on the other side.
    if (widget.side case final side? when side != old.side) _space = side;
  }

  @override
  void dispose() {
    for (final draft in _drafts.values) {
      draft.dispose();
    }
    super.dispose();
  }

  /// The address says which side is open, so that a notification about the other
  /// one is a change. Not a step to go back through.
  void _show(GroupSpace side) {
    setState(() => _space = side);
    Router.neglect(
      context,
      () => context.go('/messages/group/$_id?side=${side.name}'),
    );
  }

  Future<void> _remove(ContentRef message) async {
    final l = AppLocalizations.of(context);
    final messages = ref.read(groupMessagesProvider((_id, _space)).notifier);
    if (await confirmGroupAction(
          context,
          title: l.deleteMessageTitle,
          body: l.groupRemoveScope,
          action: l.delete,
        ) &&
        mounted &&
        await runAction(
          context,
          () => ref.read(groupsRepositoryProvider).remove(message),
        )) {
      await messages.sync(whole: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final group = widget.group;
    final space = _space;
    final anonymous = space == GroupSpace.anonymous;
    final chat = ref
        .watch(groupChatsProvider)
        .value
        ?.where((c) => c.id == _id)
        .firstOrNull;
    return LayoutBuilder(
      builder: (context, room) => Column(
        children: [
          ChatHeader(
            avatar: GroupPicture(restricted: group.restricted),
            title: group.name,
            subtitle: l.groupMemberCount(group.members),
            onBack: widget.onBack,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: l.groupTopics,
                  onPressed: () => context.go(
                    '/messages/group/$_id/topics?side=${space.name}',
                  ),
                  icon: const Icon(Icons.forum_outlined),
                ),
                IconButton(
                  tooltip: l.groupInfo,
                  onPressed: () => context.go('/messages/group/$_id/info'),
                  icon: const Icon(Icons.more_horiz),
                ),
              ],
            ),
            children: [
              // On a phone held sideways the keyboard leaves no room for it.
              if (room.maxHeight > 260)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                  child: GroupSides(
                    space,
                    unread: (side) => chat?.side(side).unread ?? 0,
                    onChanged: _show,
                  ),
                ),
            ],
          ),
          Expanded(
            child: WarmGround(
              anonymous ? AppSection.anonymous : AppSection.messages,
              child: Column(
                children: [
                  if (anonymous && room.maxHeight > 420)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                      child: QuietText(l.groupChatNotice),
                    ),
                  Expanded(child: _messages(group, space)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _messages(Group group, GroupSpace space) {
    final l = AppLocalizations.of(context);
    final side = (_id, space);
    final anonymous = space == GroupSpace.anonymous;
    final provider = groupMessagesProvider(side);
    final page = ref.watch(provider);
    final chats = ref.read(groupChatsRepositoryProvider);
    return ChatView(
      // Nothing of one side is kept for the other.
      key: ValueKey(side),
      otherName: '',
      inOrder: true,
      anonymous: anonymous,
      voice: !anonymous,
      draft: _drafts[space],
      hint: l.groupWrite,
      messages: chatLines(
        page.hasValue
            ? AsyncData(page.requireValue.messages)
            : page.whenData((p) => p.messages),
        (m) => (
          id: m.id,
          content: m.content,
          sentAt: m.sentAt,
          mine: m.mine,
          sender: (name: m.author?.name ?? m.alias ?? '', person: m.author),
          replyTo: m.replyTo,
          photos: m.photos,
          voice: m.voice,
        ),
      ),
      onRetry: () => ref.invalidate(provider),
      onOlder: page.value?.more ?? false
          ? ref.read(provider.notifier).loadOlder
          : null,
      onRead: chats.markRead,
      actions: (line) => [
        if (!line.mine)
          (
            icon: Icons.outlined_flag,
            label: l.report,
            run: () => unawaited(reportContent(context, ref, line.content.ref)),
          ),
        if (line.mine || group.role!.moderates)
          (
            icon: Icons.delete_outline,
            label: l.delete,
            run: () => unawaited(_remove(line.content.ref)),
          ),
      ],
      aboveComposer: _WritingAs(_id, space),
      // Also until it is known whether it was read, and if that fails.
      inPlaceOfComposer:
          anonymous && (ref.watch(newToAnonymousProvider).value ?? true)
          ? const _BeforeAnonymous()
          : null,
      onSend: (text, photos, voice, replyTo) async {
        final messages = ref.read(provider.notifier);
        await chats.send(
          _id,
          space,
          text,
          photos: photos,
          voice: voice,
          replyTo: replyTo,
        );
        if (!mounted) return;
        if (anonymous) ref.invalidate(groupAliasProvider(_id));
        await messages.sync();
      },
    );
  }
}

/// Whose name the next message will have.
class _WritingAs extends ConsumerWidget {
  const _WritingAs(this.group, this.space);
  final String group;
  final GroupSpace space;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final anonymous = space == GroupSpace.anonymous;
    final me = ref.watch(sessionProvider).value;
    final alias = anonymous ? ref.watch(groupAliasProvider(group)).value : null;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(4, 0, 4, 6),
      child: Row(
        spacing: 6,
        children: [
          Icon(
            anonymous ? Icons.theater_comedy_outlined : Icons.badge_outlined,
            size: 16,
            color: CampusColors.of(context).violet.color,
          ),
          Expanded(
            child: QuietText(
              !anonymous
                  ? l.groupWritingAs(
                      me?.username == null ? l.you : atUsername(me!.username!),
                    )
                  : alias == null
                  ? l.groupAliasLater
                  : l.groupWritingHidden(alias),
            ),
          ),
        ],
      ),
    );
  }
}

/// Before the first anonymous message, in place of the field to write in.
class _BeforeAnonymous extends ConsumerWidget {
  const _BeforeAnonymous();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.sm,
          children: [
            Text(l.groupWarningTitle, style: theme.textTheme.titleMedium),
            Text(l.groupWarningBody),
            FilledButton(
              onPressed: ref.read(newToAnonymousProvider.notifier).understood,
              child: Text(l.groupWarningOk),
            ),
          ],
        ),
      ),
    );
  }
}
