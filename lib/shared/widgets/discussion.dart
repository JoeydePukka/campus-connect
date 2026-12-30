import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../features/authoring/presentation/own_content_menu.dart';
import '../../features/photos/domain/photos.dart';
import '../../features/photos/presentation/photo_grid.dart';
import '../../features/stickers/domain/stickers.dart';
import '../../features/stickers/presentation/sticker_view.dart';
import '../../features/translation/presentation/translatable_text.dart';
import '../../features/voting/domain/votes.dart';
import '../../features/voting/presentation/vote_bar.dart';
import '../../l10n/generated/app_localizations.dart';
import '../models/content.dart';
import 'common.dart';
import 'composer.dart';
import 'hold_menu.dart';

/// One comment as shown on screen, whether named or anonymous.
class DiscussionEntry {
  const DiscussionEntry({
    required this.id,
    required this.name,
    required this.content,
    required this.createdAt,
    required this.menu,
    required this.votes,
    required this.onVoted,
    this.photos = const [],
    this.sticker,
    this.parentId,
    this.badge,
    this.onNameTap,
    this.deleted = false,
    this.username,
  });

  final String id;
  final String? parentId;
  final String name;
  final String? badge;

  /// Null for aliases.
  final String? username;

  /// Shown only as a placeholder above its replies.
  final bool deleted;
  final VoidCallback? onNameTap;
  final UserContent content;
  final DateTime createdAt;
  final Widget menu;
  final Votes votes;
  final VoidCallback onVoted;
  final List<Photo> photos;
  final Sticker? sticker;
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
    required this.author,
    required this.entries,
    required this.onSend,
    this.photos = ComposerPhotos.named,
    this.startWithReply = false,
    this.showComment,
  });

  /// The opening item. Its reply button calls the function it is given.
  final Widget Function(VoidCallback onReply) header;

  /// Who wrote the opening item, as shown to the reader.
  final String author;

  /// Opens ready to answer the opening item.
  final bool startWithReply;

  /// The comment to scroll to, after a tap on a notification about it.
  final String? showComment;
  final List<DiscussionEntry> entries;
  final ComposerPhotos photos;
  final Future<void> Function(
    String text,
    String? parentId,
    List<String> photos,
    String? sticker,
  )
  onSend;

  @override
  State<DiscussionView> createState() => _DiscussionViewState();
}

class _DiscussionViewState extends State<DiscussionView> {
  final _composer = FocusNode();

  /// A null id means the opening item.
  ({String? id, String name})? _replyTo;

  final _keys = <String, GlobalKey>{};
  late String? _toShow = widget.showComment;
  String? _highlighted;
  Timer? _highlight;

  @override
  void initState() {
    super.initState();
    if (widget.startWithReply) {
      _replyTo = (id: null, name: widget.author);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _composer.requestFocus();
      });
    }
    _showRequested();
  }

  @override
  void didUpdateWidget(DiscussionView old) {
    super.didUpdateWidget(old);
    if (widget.showComment != old.showComment) _toShow = widget.showComment;
    _keys.removeWhere((id, _) => !widget.entries.any((e) => e.id == id));
    _showRequested();
  }

  /// Waits until the comment is there: it can arrive after the page.
  void _showRequested() {
    final id = _toShow;
    if (id == null || !widget.entries.any((e) => e.id == id)) return;
    _toShow = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _keys[id]?.currentContext;
      if (!mounted || target == null) return;
      unawaited(
        Scrollable.ensureVisible(
          target,
          alignment: 0.4,
          duration: const Duration(milliseconds: 250),
        ),
      );
      setState(() => _highlighted = id);
      _highlight?.cancel();
      _highlight = Timer(const Duration(seconds: 2), () {
        if (mounted) setState(() => _highlighted = null);
      });
    });
  }

  @override
  void dispose() {
    _highlight?.cancel();
    _composer.dispose();
    super.dispose();
  }

  void _reply(String? id, String name) {
    setState(() => _replyTo = (id: id, name: name));
    _composer.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final rows = arrangeReplies(widget.entries);
    final byId = {for (final e in widget.entries) e.id: e};
    return WithComposer(
      // Built whole rather than lazily, so that any comment can be shown.
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            widget.header(() => _reply(null, widget.author)),
            const SizedBox(height: AppSpacing.md),
            if (rows.isEmpty)
              EmptyState(
                icon: Icons.chat_bubble_outline,
                text: l.emptyComments,
              ),
            for (final (entry, isReply) in rows)
              Padding(
                key: _keys.putIfAbsent(entry.id, GlobalKey.new),
                padding: EdgeInsetsDirectional.only(
                  start: isReply ? AppSpacing.lg : 0,
                  bottom: AppSpacing.sm,
                ),
                child: _EntryCard(
                  entry,
                  parent: byId[entry.parentId],
                  highlighted: entry.id == _highlighted,
                  onReply: () => _reply(entry.id, entry.name),
                ),
              ),
          ],
        ),
      ),
      composer: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Composer(
          focusNode: _composer,
          hint: l.commentHint,
          sendLabel: l.send,
          replyingTo: _replyTo?.name,
          onCancelReply: () => setState(() => _replyTo = null),
          photos: widget.photos,
          stickers: ComposerStickers.named,
          onSend: (text, photos, sticker) async {
            await widget.onSend(text, _replyTo?.id, photos, sticker);
            if (mounted) setState(() => _replyTo = null);
          },
        ),
      ),
    );
  }
}

class _EntryCard extends StatelessWidget {
  const _EntryCard(
    this.entry, {
    required this.onReply,
    required this.highlighted,
    this.parent,
  });
  final DiscussionEntry entry;

  /// What it answers, unless that is hidden from the reader.
  final DiscussionEntry? parent;
  final VoidCallback onReply;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final shape = highlighted
        ? RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: theme.colorScheme.primary, width: 2),
          )
        : null;
    final quiet = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    if (entry.deleted) {
      return Card(
        shape: shape,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Text(
            l.deletedComment,
            style: quiet?.copyWith(fontStyle: FontStyle.italic),
          ),
        ),
      );
    }
    return HoldMenu(
      text: entry.content.text,
      onReply: onReply,
      child: Card(
        shape: shape,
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
                          [
                            if (entry.username case final username?)
                              atUsername(username),
                            writtenAt(context, entry.createdAt, entry.content),
                          ].join(' · '),
                          style: quiet,
                        ),
                      ],
                    ),
                  ),
                  entry.menu,
                ],
              ),
              // All replies share one indent, so say which comment this answers.
              if (parent case final parent? when !parent.deleted)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8, bottom: 4),
                  child: Text(
                    '${l.replyingTo(parent.name)}: '
                    '\u2068${contentPreview(l, parent.content.text, hasSticker: parent.sticker != null)}\u2069',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: quiet,
                  ),
                ),
              if (entry.content.text.isNotEmpty)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: TranslatableText(
                    entry.content,
                    style: theme.textTheme.bodyMedium,
                    selectable: !HoldMenu.replacesSelection,
                  ),
                ),
              if (entry.sticker case final sticker?)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: StickerView(sticker),
                ),
              PhotoGrid(entry.photos),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  VoteBar(
                    item: entry.content.ref,
                    votes: entry.votes,
                    onVoted: entry.onVoted,
                  ),
                  ReplyButton(name: entry.name, onPressed: onReply),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ReplyButton extends StatelessWidget {
  const ReplyButton({super.key, required this.name, required this.onPressed});

  /// Whose words are answered. Only read aloud, to tell the buttons apart.
  final String name;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return TextButton.icon(
      onPressed: onPressed,
      icon: const Icon(Icons.reply, size: 18),
      label: Text(l.reply, semanticsLabel: '${l.reply}, $name'),
    );
  }
}
