import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../features/anonymous/presentation/alias_colors.dart';
import '../../features/authoring/presentation/own_content_menu.dart';
import '../../features/photos/domain/photos.dart';
import '../../features/photos/presentation/photo_grid.dart';
import '../../features/safety/presentation/safety_menu.dart';
import '../../features/stickers/domain/stickers.dart';
import '../../features/stickers/presentation/sticker_view.dart';
import '../../features/translation/presentation/translatable_text.dart';
import '../../features/translation/presentation/translate_action.dart';
import '../../features/voting/domain/votes.dart';
import '../../features/voting/presentation/vote_bar.dart';
import '../../l10n/generated/app_localizations.dart';
import '../models/content.dart';
import 'action_menu.dart';
import 'chat_view.dart';
import 'common.dart';
import 'composer.dart';
import 'hold_menu.dart';

/// [text] with the mentions that [pattern] finds in bold and in the colour of
/// whom they name. Its second group is the mention. Those for which [colorOf]
/// returns null stay ordinary text. Each is kept in its own direction, so "@"
/// stays in front within Arabic text.
TextSpan markMentions(
  String text,
  RegExp pattern,
  Color? Function(RegExpMatch match) colorOf,
) {
  final parts = <InlineSpan>[];
  var end = 0;
  for (final match in pattern.allMatches(text)) {
    final color = colorOf(match);
    if (color == null) continue;
    parts
      ..add(TextSpan(text: text.substring(end, match.start + match[1]!.length)))
      ..add(
        TextSpan(
          text: '\u2066${match[2]}\u2069',
          style: TextStyle(color: color, fontWeight: FontWeight.w700),
        ),
      );
    end = match.end;
  }
  return TextSpan(
    children: [
      ...parts,
      TextSpan(text: text.substring(end)),
    ],
  );
}

typedef SendComment = Future<void> Function(
  String text, {
  required String? parentId,
  required List<String> photos,
  required String? sticker,
  required String key,
});

/// One comment as shown on screen, whether named or anonymous.
class DiscussionEntry {
  const DiscussionEntry({
    required this.id,
    required this.number,
    required this.name,
    required this.mine,
    required this.content,
    required this.createdAt,
    this.parentId,
    this.username,
    this.onNameTap,
    this.onBlock,
    this.deleted = false,
    this.votes = const Votes(),
    this.photos = const [],
    this.sticker,
    this.format,
  });

  final String id;
  final String? parentId;

  /// Tells the writers of one discussion apart, by colour. 0 wrote the opening
  /// text. For aliases it is the alias number.
  final int number;
  final String name;

  /// Null for aliases.
  final String? username;

  /// Whether the reader wrote it.
  final bool mine;
  final VoidCallback? onNameTap;

  /// Null where the writer cannot be blocked, as for aliases.
  final VoidCallback? onBlock;

  /// Only a placeholder that keeps its replies in place.
  final bool deleted;
  final UserContent content;
  final DateTime createdAt;
  final Votes votes;
  final List<Photo> photos;
  final Sticker? sticker;

  /// Shows its text with mentions marked. Null if there are none.
  final TextSpan Function(String text)? format;
}

/// Oldest first by the server's time, each comment once. Equal times are
/// settled by id, so the order never depends on how comments arrived.
List<DiscussionEntry> arrangeEntries(Iterable<DiscussionEntry> entries) =>
    {for (final e in entries) e.id: e}.values.toList()..sort((a, b) {
      final byTime = a.createdAt.compareTo(b.createdAt);
      return byTime != 0 ? byTime : a.id.compareTo(b.id);
    });

/// One discussion, named or anonymous: what started it, then every comment in
/// the order it was written. Replies stay in that order and quote what they
/// answer.
class DiscussionView extends StatefulWidget {
  const DiscussionView({
    super.key,
    required this.id,
    required this.entries,
    required this.author,
    required this.header,
    required this.onChanged,
    required this.onSend,
    this.startWithReply = false,
    this.showComment,
    this.photos = ComposerPhotos.named,
    this.stickers = ComposerStickers.named,
    this.mentions = const [],
    this.notice,
  });

  /// Of what started it. Decides everyone's colours, see [AliasColors].
  final String id;
  final List<DiscussionEntry> entries;

  /// Who wrote the opening text, as shown to the reader.
  final String author;

  /// The opening text. Its reply button calls the function it is given.
  final Widget Function(VoidCallback onReply) header;
  final VoidCallback onChanged;
  final SendComment onSend;

  /// Opens ready to answer the opening text.
  final bool startWithReply;

  /// The comment to scroll to, after a tap on a notification about it.
  final String? showComment;
  final ComposerPhotos photos;
  final ComposerStickers stickers;

  /// Whom the writer can mention with "@".
  final List<MentionOption> mentions;

  /// See [Composer.notice].
  final String? Function(String text)? notice;

  @override
  State<DiscussionView> createState() => _DiscussionViewState();
}

class _DiscussionViewState extends State<DiscussionView> {
  final _composer = FocusNode();
  final _scroll = ScrollController();
  final _keys = <String, GlobalKey>{};
  late List<DiscussionEntry> _entries = arrangeEntries(widget.entries);

  DiscussionEntry? _replyTo;
  bool _replyToOpening = false;

  late String? _toShow = widget.showComment;
  String? _highlighted;
  Timer? _highlight;
  bool _awayFromEnd = false;

  /// True for the one layout in which newer comments first appear.
  bool _arrived = false;

  /// What was sent last without success, and its key: sending the same again
  /// must not comment twice.
  (String, String)? _unsent;

  @override
  void initState() {
    super.initState();
    if (widget.startWithReply) {
      _replyToOpening = true;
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
    final before = _entries;
    final next = arrangeEntries(widget.entries);
    final place = _place();
    _entries = next;
    _keys.removeWhere((id, _) => !next.any((c) => c.id == id));

    final newest = next.lastOrNull;
    final arrived = newest != null && newest.id != before.lastOrNull?.id;
    if (arrived && !before.any((c) => c.id == newest.id)) {
      _arrived = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _arrived = false;
        // One's own comment is always worth seeing.
        if (mounted && newest.mine) _toEnd();
      });
    }
    if (place != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _keep(place));
    }
    _showRequested();
  }

  @override
  void dispose() {
    _highlight?.cancel();
    _composer.dispose();
    _scroll.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------ scrolling

  bool get _atEnd =>
      _scroll.hasClients && _scroll.position.extentAfter <= _FollowEnd.near;

  double? _top(String id) {
    final box = _keys[id]?.currentContext?.findRenderObject();
    return box is RenderBox && box.attached && box.hasSize
        ? box.localToGlobal(Offset.zero).dy
        : null;
  }

  /// The first comment in view and where it is. New comments go below, so it
  /// normally stays put by itself; one that arrives late can land above it.
  (String, double)? _place() {
    // While it moves on its way to a comment, correcting would stop it.
    if (!_scroll.hasClients ||
        _atEnd ||
        _scroll.position.isScrollingNotifier.value) {
      return null;
    }
    final view = context.findRenderObject();
    if (view is! RenderBox || !view.hasSize) return null;
    final edge = view.localToGlobal(Offset.zero).dy;
    for (final comment in _entries) {
      final top = _top(comment.id);
      if (top != null && top >= edge) return (comment.id, top);
    }
    return null;
  }

  void _keep((String, double) place) {
    if (!mounted || !_scroll.hasClients) return;
    final top = _top(place.$1);
    if (top == null || (top - place.$2).abs() < 1) return;
    _scroll.jumpTo(
      (_scroll.offset + top - place.$2).clamp(
        0,
        _scroll.position.maxScrollExtent,
      ),
    );
  }

  void _toEnd() {
    if (!_scroll.hasClients) return;
    unawaited(
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      ),
    );
  }

  void _showRequested() {
    final id = _toShow;
    if (id == null || !_entries.any((c) => c.id == id)) return;
    _toShow = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _show(id);
    });
  }

  void _show(String id) {
    final target = _keys[id]?.currentContext;
    if (target == null) return;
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
  }

  // ------------------------------------------------------------ writing

  void _reply(DiscussionEntry? comment) {
    setState(() {
      _replyTo = comment;
      _replyToOpening = comment == null;
    });
    _composer.requestFocus();
  }

  void _cancelReply() => setState(() {
    _replyTo = null;
    _replyToOpening = false;
  });

  Future<void> _send(String text, List<String> photos, String? sticker) async {
    final what = [_replyTo?.id, sticker, text, ...photos].join('\n');
    final key = _unsent?.$1 == what ? _unsent!.$2 : _randomId();
    _unsent = (what, key);
    await widget.onSend(
      text,
      parentId: _replyTo?.id,
      photos: photos,
      sticker: sticker,
      key: key,
    );
    _unsent = null;
    if (mounted) _cancelReply();
  }

  // ------------------------------------------------------------ layout

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return WithComposer(
      body: Stack(
        children: [
          NotificationListener<ScrollMetricsNotification>(
            onNotification: (n) {
              if (n.depth == 0) _noteEnd();
              return false;
            },
            child: NotificationListener<ScrollUpdateNotification>(
              onNotification: (n) {
                if (n.depth == 0) _noteEnd();
                return false;
              },
              child: _timeline(l),
            ),
          ),
          if (_awayFromEnd)
            PositionedDirectional(
              end: AppSpacing.md,
              bottom: AppSpacing.sm,
              child: IconButton.filledTonal(
                tooltip: l.newestMessages,
                onPressed: _toEnd,
                icon: const Icon(Icons.arrow_downward),
              ),
            ),
        ],
      ),
      composer: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
        child: Composer(
          pill: true,
          focusNode: _composer,
          hint: l.commentHint,
          sendLabel: l.send,
          photos: widget.photos,
          stickers: widget.stickers,
          mentions: widget.mentions,
          notice: widget.notice,
          replyingTo: _replyToOpening ? widget.author : _replyTo?.name,
          replyingToText: switch (_replyTo) {
            null => null,
            final c => contentPreview(
              l,
              c.content.text,
              hasSticker: c.sticker != null,
            ),
          },
          onCancelReply: _cancelReply,
          onSend: _send,
        ),
      ),
    );
  }

  void _noteEnd() {
    final away = _scroll.hasClients && _scroll.position.extentAfter > 400;
    if (away != _awayFromEnd && mounted) setState(() => _awayFromEnd = away);
  }

  // Built whole rather than lazily: a quote or a notification can then lead to
  // any comment, and the reader's place can be kept exactly.
  Widget _timeline(AppLocalizations l) => LayoutBuilder(
    builder: (context, constraints) {
      final byId = {for (final c in _entries) c.id: c};
      return SingleChildScrollView(
        controller: _scroll,
        physics: _FollowEnd(() => _arrived),
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            widget.header(() => _reply(null)),
            if (_entries.isEmpty)
              EmptyState(
                icon: Icons.chat_bubble_outline,
                text: l.emptyComments,
              ),
            for (final (i, c) in _entries.indexed) ...[
              if (i == 0 ||
                  !DateUtils.isSameDay(_entries[i - 1].createdAt, c.createdAt))
                DayLabel(c.createdAt)
              else
                const SizedBox(height: AppSpacing.sm),
              Align(
                key: _keys.putIfAbsent(c.id, GlobalKey.new),
                alignment: c.mine && !c.deleted
                    ? AlignmentDirectional.centerEnd
                    : AlignmentDirectional.centerStart,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: ((constraints.maxWidth - 24) * 0.88).clamp(
                      0,
                      520,
                    ),
                  ),
                  child: _Bubble(
                    c,
                    discussion: widget.id,
                    highlighted: c.id == _highlighted,
                    quote: c.parentId == null || c.deleted
                        ? null
                        : _quote(context, byId[c.parentId]),
                    onReply: () => _reply(c),
                    onChanged: widget.onChanged,
                  ),
                ),
              ),
            ],
          ],
        ),
      );
    },
  );

  Widget _quote(BuildContext context, DiscussionEntry? parent) {
    final l = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    if (parent == null || parent.deleted) {
      return QuotedMessage(
        name: parent == null ? l.earlierMessage : l.deletedComment,
        ink: scheme.onSurface,
        accent: scheme.onSurfaceVariant,
        onTap: parent == null ? null : () => _show(parent.id),
      );
    }
    return QuotedMessage(
      name: parent.name,
      text: contentPreview(
        l,
        parent.content.text,
        hasSticker: parent.sticker != null,
      ),
      maxLines: 2,
      ink: scheme.onSurface,
      accent: AliasColors.of(context, widget.id, parent.number).name,
      onTap: () => _show(parent.id),
    );
  }
}

/// A version 4 UUID.
String _randomId() {
  final random = Random.secure();
  final bytes = List.generate(16, (_) => random.nextInt(256));
  bytes[6] = bytes[6] & 0x0f | 0x40;
  bytes[8] = bytes[8] & 0x3f | 0x80;
  final hex = [for (final b in bytes) b.toRadixString(16).padLeft(2, '0')]
      .join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

/// Follows new comments when the reader is already at the end, and keeps the
/// end in view when the keyboard opens. Otherwise nothing moves.
class _FollowEnd extends ScrollPhysics {
  const _FollowEnd(this.arrived, {super.parent});
  final bool Function() arrived;

  static const near = 80.0;

  @override
  _FollowEnd applyTo(ScrollPhysics? ancestor) =>
      _FollowEnd(arrived, parent: buildParent(ancestor));

  @override
  double adjustPositionForNewDimensions({
    required ScrollMetrics oldPosition,
    required ScrollMetrics newPosition,
    required bool isScrolling,
    required double velocity,
  }) {
    final shrank =
        newPosition.viewportDimension < oldPosition.viewportDimension;
    // Only newPosition has the current offset: oldPosition's dates from the last
    // change of dimensions.
    if ((arrived() || shrank) &&
        newPosition.pixels >= oldPosition.maxScrollExtent - near) {
      return newPosition.maxScrollExtent;
    }
    return super.adjustPositionForNewDimensions(
      oldPosition: oldPosition,
      newPosition: newPosition,
      isScrolling: isScrolling,
      velocity: velocity,
    );
  }
}

class _Bubble extends ConsumerWidget {
  const _Bubble(
    this.comment, {
    required this.discussion,
    required this.highlighted,
    required this.quote,
    required this.onReply,
    required this.onChanged,
  });

  final DiscussionEntry comment;
  final String discussion;
  final bool highlighted;
  final Widget? quote;
  final VoidCallback onReply;
  final VoidCallback onChanged;

  Future<void> _open(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final content = comment.content;
    return showActions(context, [
      MenuAction(Icons.reply, l.reply, onReply),
      if (translateAction(ref, l, content) case final translate?)
        MenuAction(Icons.translate, translate.label, translate.run),
      if (content.text.isNotEmpty)
        MenuAction(Icons.copy, l.copyText, () async {
          await Clipboard.setData(ClipboardData(text: content.text));
          messenger.showSnackBar(SnackBar(content: Text(l.textCopied)));
        }),
      if (comment.mine) ...[
        if (content.text.isNotEmpty)
          MenuAction(
            Icons.edit_outlined,
            l.edit,
            content.canEdit
                ? () => editContent(context, content, onChanged)
                : null,
            note: content.canEdit ? null : l.editWindow,
          ),
        MenuAction(
          Icons.delete_outline,
          l.delete,
          () => deleteContent(context, ref, content, onChanged),
          destructive: true,
        ),
      ] else ...[
        MenuAction(
          Icons.flag_outlined,
          l.report,
          () => reportContent(context, ref, content.ref),
        ),
        if (comment.onBlock case final block?)
          MenuAction(
            Icons.block,
            l.block(comment.name),
            block,
            destructive: true,
          ),
      ],
    ]);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final quiet = theme.textTheme.labelSmall?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: highlighted
          ? BorderSide(color: scheme.primary, width: 2)
          : BorderSide.none,
    );

    if (comment.deleted) {
      return Material(
        color: scheme.surfaceContainerLow,
        shape: shape,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Text(
            l.deletedComment,
            style: quiet?.copyWith(fontStyle: FontStyle.italic),
          ),
        ),
      );
    }

    final colors = AliasColors.of(context, discussion, comment.number);
    final role = [
      if (comment.mine) l.you,
      if (!comment.mine && comment.number == 0) l.originalPoster,
    ].firstOrNull;

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Padding between them, because IntrinsicWidth leaves out `spacing`.
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (final part in [
              NameLink(
                comment.name,
                color: colors.name,
                onTap: comment.onNameTap,
              ),
              if (role != null) Text(role, style: quiet),
              Text(
                [
                  if (comment.username case final username?)
                    atUsername(username),
                  formatClock(context, comment.createdAt),
                  if (comment.content.edited) l.edited,
                ].join(' · '),
                style: quiet,
              ),
            ])
              Padding(
                padding: const EdgeInsetsDirectional.only(end: AppSpacing.sm),
                child: part,
              ),
          ],
        ),
        ?quote,
        if (comment.content.text.isNotEmpty)
          TranslatableText(
            comment.content,
            style: theme.textTheme.bodyMedium,
            selectable: !HoldMenu.replacesSelection,
            offer: false,
            format: comment.format,
          ),
        if (comment.sticker case final sticker?)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: StickerView(sticker),
          ),
        PhotoGrid(comment.photos),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            VoteBar(
              item: comment.content.ref,
              votes: comment.votes,
              onVoted: onChanged,
              compact: true,
            ),
            IconButton(
              tooltip: l.reply,
              style: compactButton,
              onPressed: onReply,
              icon: Icon(Icons.reply, size: 18, semanticLabel: comment.name),
            ),
            Builder(
              // Its own context, so the menu opens at the button.
              builder: (button) => IconButton(
                tooltip: l.more,
                style: compactButton,
                onPressed: () => _open(button, ref),
                icon: const Icon(Icons.more_horiz, size: 18),
              ),
            ),
          ],
        ),
      ],
    );

    return Material(
      color: colors.bubble,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        // With a mouse the text can be selected, and the menu has its button.
        onLongPress: HoldMenu.replacesSelection
            ? () => _open(context, ref)
            : null,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(12, 4, 8, 0),
          // As narrow as what it says, except around photos.
          child: comment.photos.isEmpty ? IntrinsicWidth(child: body) : body,
        ),
      ),
    );
  }
}
