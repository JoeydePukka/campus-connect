import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../backend/backend_providers.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/common.dart';
import '../../../shared/widgets/discussion.dart';
import '../../anonymous/presentation/alias_colors.dart';
import '../../friends/presentation/person_sheet.dart';
import '../../safety/presentation/safety_menu.dart';
import '../domain/feed_repository.dart';
import 'feed_providers.dart';
import 'post_card.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/app_header.dart';

class PostScreen extends ConsumerWidget {
  const PostScreen(
    this.postId, {
    super.key,
    this.startWithReply = false,
    this.showComment,
  });
  final String postId;
  final bool startWithReply;

  /// The comment a notification was about.
  final String? showComment;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUserIdProvider);
    final myUsername = ref.watch(
      sessionProvider.select((s) => s.value?.username),
    );
    final comments = ref.watch(commentsProvider(postId));
    void refresh() {
      ref.invalidate(commentsProvider(postId));
      ref.invalidate(postProvider(postId));
      ref.invalidate(postsProvider);
    }

    return Scaffold(
      appBar: AppHeader(
        section: AppSection.home,
        title: AppLocalizations.of(context).commentsTitle,
      ),
      body: ContentWidth(
        child: AsyncBody(
          value: ref.watch(postProvider(postId)),
          onRetry: refresh,
          builder: (post) => AsyncBody(
            value: comments,
            onRetry: refresh,
            builder: (comments) {
              final numbers = _numbers(post, comments);
              Color colorOf(String personId) =>
                  AliasColors.of(context, postId, numbers[personId]!).name;
              // Everyone the reader can see here, which is whom the server
              // accepts.
              final present = {
                for (final person in [
                  post.author,
                  for (final c in comments)
                    if (!c.deleted) c.author,
                ])
                  ?person.username: person,
              };
              return DiscussionView(
                key: ValueKey(postId),
                id: postId,
                header: (reply) => PostCard(post, onReply: reply),
                author: post.author.name,
                startWithReply: startWithReply,
                showComment: showComment,
                onChanged: refresh,
                mentions: [
                  for (final MapEntry(key: username, value: person)
                      in present.entries)
                    if (person.id != me)
                      (
                        name: username,
                        label: person.name,
                        color: colorOf(person.id),
                      ),
                ],
                notice: (text) {
                  final unknown = usernamesIn(text)
                      .difference({...present.keys, ?myUsername});
                  return unknown.isEmpty
                      ? null
                      : AppLocalizations.of(context)
                            .mentionUnknown(unknown.map(atUsername).join(', '));
                },
                entries: [
                  for (final c in comments)
                    DiscussionEntry(
                      id: c.id,
                      parentId: c.parentId,
                      number: numbers[c.author.id]!,
                      name: c.author.name,
                      username: c.author.username,
                      mine: c.author.id == me,
                      onNameTap: c.author.id == me
                          ? null
                          : () => showPersonSheet(
                              context,
                              ref,
                              c.author,
                              onBlocked: refresh,
                            ),
                      onBlock: () =>
                          blockPerson(context, ref, c.author, refresh),
                      deleted: c.deleted,
                      content: c.content,
                      createdAt: c.createdAt,
                      votes: c.votes,
                      photos: c.photos,
                      sticker: c.sticker,
                      format: c.mentions.isEmpty
                          ? null
                          : (text) =>
                                markMentions(text, usernameMention, (match) {
                                  final name = match[3]!.toLowerCase();
                                  if (!c.mentions.contains(name)) return null;
                                  // They may have left since.
                                  final person = present[name];
                                  return person == null
                                      ? Theme.of(context).colorScheme.primary
                                      : colorOf(person.id);
                                }),
                    ),
                ],
                onSend:
                    (
                      text, {
                      required parentId,
                      required photos,
                      required sticker,
                      required key,
                    }) async {
                      await ref
                          .read(feedRepositoryProvider)
                          .addComment(
                            postId,
                            text,
                            parentId: parentId,
                            photos: photos,
                            sticker: sticker,
                          );
                      refresh();
                    },
              );
            },
          ),
        ),
      ),
    );
  }

  /// A number for everyone in the discussion, which gives them their colour:
  /// 0 for the post's author, then in the order in which they first wrote.
  static Map<String, int> _numbers(Post post, List<PostComment> comments) {
    final numbers = {post.author.id: 0};
    final inOrder = [...comments]
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    for (final c in inOrder) {
      numbers.putIfAbsent(c.author.id, () => numbers.length);
    }
    return numbers;
  }
}
