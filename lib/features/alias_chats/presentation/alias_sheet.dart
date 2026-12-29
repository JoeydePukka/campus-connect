import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/common.dart';
import '../../anonymous/domain/anonymous_repository.dart';
import '../domain/alias_chats_repository.dart';
import 'alias_chats_providers.dart';

enum _Action { ask, open }

/// Opened by tapping an alias: ask for a private chat, or go to it.
Future<void> showAliasSheet(
  BuildContext context,
  WidgetRef ref, {
  required String threadId,
  required int aliasNumber,
  VoidCallback? onAsked,
}) async {
  final l = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final repository = ref.read(aliasChatsRepositoryProvider);
  ref.invalidate(aliasChatsProvider);
  final result = await showModalBottomSheet<(_Action, String?)>(
    context: context,
    // Above the message bar, which would otherwise cover the buttons.
    useRootNavigator: true,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => _AliasSheet(threadId, aliasNumber),
  );
  if (result == null || !context.mounted) return;
  final (action, chatId) = result;
  if (action == _Action.open) {
    context.go('/messages/alias/$chatId');
    return;
  }
  if (await runAction(
    context,
    () => repository.requestChat(threadId, aliasNumber),
  )) {
    messenger.showSnackBar(
      SnackBar(content: Text(l.aliasRequestSent(aliasName(aliasNumber)))),
    );
    if (!context.mounted) return;
    ref.invalidate(aliasChatsProvider);
    onAsked?.call();
  }
}

class _AliasSheet extends ConsumerWidget {
  const _AliasSheet(this.threadId, this.aliasNumber);
  final String threadId;
  final int aliasNumber;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final alias = aliasName(aliasNumber);
    final mine = ref.watch(myAliasProvider(threadId));

    Widget actions(List<AliasChat> chats) {
      final chat = chats
          .where((c) => c.threadId == threadId && c.aliasNumber == aliasNumber)
          .firstOrNull;
      return switch (chat?.status) {
        null => FilledButton.icon(
          onPressed: () => Navigator.pop(context, (_Action.ask, null)),
          icon: const Icon(Icons.person_add_alt),
          label: Text(l.askToChat),
        ),
        AliasChatStatus.outgoing => Text(
          l.requestPending(alias),
          textAlign: TextAlign.center,
        ),
        _ => FilledButton.icon(
          onPressed: () => Navigator.pop(context, (_Action.open, chat!.id)),
          icon: const Icon(Icons.chat_outlined),
          label: Text(l.openChat),
        ),
      };
    }

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.md,
          children: [
            Text(
              alias,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge,
            ),
            AsyncBody(
              value: mine,
              onRetry: () => ref.invalidate(myAliasProvider(threadId)),
              builder: (mine) => mine == aliasNumber
                  ? Text(l.aliasIsYou, textAlign: TextAlign.center)
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: AppSpacing.md,
                      children: [
                        Text(
                          l.aliasSheetInfo(alias),
                          textAlign: TextAlign.center,
                        ),
                        AsyncBody(
                          value: ref.watch(aliasChatsProvider),
                          onRetry: () => ref.invalidate(aliasChatsProvider),
                          builder: actions,
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
