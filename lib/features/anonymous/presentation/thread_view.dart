import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/composer.dart';
import '../../../shared/widgets/discussion.dart';
import '../../alias_chats/presentation/alias_sheet.dart';
import '../domain/anonymous_repository.dart';
import 'alias_colors.dart';

/// An anonymous discussion: a [DiscussionView] in which everyone is an alias.
class ThreadView extends ConsumerWidget {
  const ThreadView({
    super.key,
    required this.threadId,
    required this.comments,
    required this.myAlias,
    required this.header,
    required this.onChanged,
    required this.onSend,
    this.startWithReply = false,
    this.showComment,
  });

  final String threadId;
  final List<AnonymousComment> comments;

  /// Null until the reader takes part.
  final int? myAlias;
  final Widget Function(VoidCallback onReply) header;
  final VoidCallback onChanged;
  final SendComment onSend;
  final bool startWithReply;
  final String? showComment;

  /// Everyone the reader can see here, which is whom the server accepts.
  Set<int> get _present => {
    0,
    for (final c in comments)
      if (!c.deleted) c.aliasNumber,
  };

  /// Says so before sending when a mention would reach nobody.
  String? _notice(BuildContext context, String text) {
    final unknown = mentionsIn(text).difference({..._present, ?myAlias});
    if (unknown.isEmpty) return null;
    return AppLocalizations.of(context)
        .mentionUnknown(unknown.map((n) => '@${aliasName(n)}').join(', '));
  }

  /// The comment with its mentions in the colours of whom they name. Each is
  /// kept in its own direction, so "@" stays in front within Arabic text.
  TextSpan _format(
    BuildContext context,
    AnonymousComment comment,
    String text,
  ) {
    final parts = <InlineSpan>[];
    var end = 0;
    for (final match in mentionPattern.allMatches(text)) {
      final alias = int.parse(match[3]!);
      if (!comment.mentions.contains(alias)) continue;
      final start = match.start + match[1]!.length;
      parts
        ..add(TextSpan(text: text.substring(end, start)))
        ..add(
          TextSpan(
            text: '\u2066${match[2]}\u2069',
            style: TextStyle(
              color: AliasColors.of(context, threadId, alias).name,
              fontWeight: FontWeight.w700,
            ),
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

  @override
  Widget build(BuildContext context, WidgetRef ref) => DiscussionView(
    id: threadId,
    author: aliasName(0),
    header: header,
    onChanged: onChanged,
    onSend: onSend,
    startWithReply: startWithReply,
    showComment: showComment,
    photos: ComposerPhotos.anonymous,
    stickers: ComposerStickers.anonymous,
    mentions: [
      for (final alias in _present.toList()..sort())
        if (alias != myAlias)
          (
            name: aliasName(alias),
            color: AliasColors.of(context, threadId, alias).name,
          ),
    ],
    notice: (text) => _notice(context, text),
    entries: [
      for (final c in comments)
        DiscussionEntry(
          id: c.id,
          parentId: c.parentId,
          number: c.aliasNumber,
          name: c.alias,
          mine: c.aliasNumber == myAlias,
          onNameTap: c.aliasNumber == myAlias
              ? null
              : () => showAliasSheet(
                  context,
                  ref,
                  threadId: threadId,
                  aliasNumber: c.aliasNumber,
                  onAsked: onChanged,
                ),
          deleted: c.deleted,
          content: c.content,
          createdAt: c.createdAt,
          votes: c.votes,
          photos: c.photos,
          sticker: c.sticker,
          format: c.mentions.isEmpty
              ? null
              : (text) => _format(context, c, text),
        ),
    ],
  );
}
