import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../features/translation/presentation/translatable_text.dart';
import '../../l10n/generated/app_localizations.dart';
import '../models/content.dart';
import 'common.dart';
import 'composer.dart';

/// One comment as shown on screen, whether named or anonymous.
class DiscussionEntry {
  const DiscussionEntry({
    required this.id,
    required this.name,
    required this.content,
    required this.createdAt,
    required this.menu,
    this.parentId,
    this.badge,
    this.onNameTap,
  });

  final String id;
  final String? parentId;
  final String name;
  final String? badge;
  final VoidCallback? onNameTap;
  final UserContent content;
  final DateTime createdAt;
  final Widget menu;
}

/// Parents followed by their replies. Deeper replies stay at one indent so
/// long threads remain readable on phones.
List<(DiscussionEntry, bool isReply)> arrangeReplies(
  List<DiscussionEntry> entries,
) {
  final ids = {for (final e in entries) e.id};
  final children = <String, List<DiscussionEntry>>{};
  final roots = <DiscussionEntry>[];
  for (final entry in entries) {
    final parent = entry.parentId;
    // A reply whose parent is hidden (for example, blocked) is still shown.
    if (parent == null || !ids.contains(parent)) {
      roots.add(entry);
    } else {
      (children[parent] ??= []).add(entry);
    }
  }
  final result = <(DiscussionEntry, bool)>[];
  void visit(DiscussionEntry entry, bool isReply) {
    result.add((entry, isReply));
    for (final child in children[entry.id] ?? const <DiscussionEntry>[]) {
      visit(child, true);
    }
  }

  for (final root in roots) {
    visit(root, false);
  }
  return result;
}

/// The body of a discussion page: the opening item, comments and a composer.
class DiscussionView extends StatefulWidget {
  const DiscussionView({
    super.key,
    required this.header,
    required this.entries,
    required this.onSend,
  });

  final Widget header;
  final List<DiscussionEntry> entries;
  final Future<void> Function(String text, String? parentId) onSend;

  @override
  State<DiscussionView> createState() => _DiscussionViewState();
}

class _DiscussionViewState extends State<DiscussionView> {
  DiscussionEntry? _replyTo;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final rows = arrangeReplies(widget.entries);
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              widget.header,
              const SizedBox(height: AppSpacing.md),
              if (rows.isEmpty)
                EmptyState(
                  icon: Icons.chat_bubble_outline,
                  text: l.emptyComments,
                ),
              for (final (entry, isReply) in rows)
                Padding(
                  key: ValueKey(entry.id),
                  padding: EdgeInsetsDirectional.only(
                    start: isReply ? AppSpacing.lg : 0,
                    bottom: AppSpacing.sm,
                  ),
                  child: _EntryCard(
                    entry,
                    onReply: () => setState(() => _replyTo = entry),
                  ),
                ),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Composer(
              hint: l.commentHint,
              sendLabel: l.send,
              replyingTo: _replyTo?.name,
              onCancelReply: () => setState(() => _replyTo = null),
              onSend: (text) async {
                await widget.onSend(text, _replyTo?.id);
                if (mounted) setState(() => _replyTo = null);
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _EntryCard extends StatelessWidget {
  const _EntryCard(this.entry, {required this.onReply});
  final DiscussionEntry entry;
  final VoidCallback onReply;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(12, 4, 4, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: AppSpacing.sm,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      NameLink(entry.name, onTap: entry.onNameTap),
                      if (entry.badge case final badge?)
                        Text(
                          badge,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.tertiary,
                          ),
                        ),
                      Text(
                        formatTimestamp(context, entry.createdAt),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                entry.menu,
              ],
            ),
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: TranslatableText(
                entry.content,
                style: theme.textTheme.bodyMedium,
              ),
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(onPressed: onReply, child: Text(l.reply)),
            ),
          ],
        ),
      ),
    );
  }
}
