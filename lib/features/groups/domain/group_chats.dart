import '../../../shared/models/content.dart';
import '../../../shared/models/person.dart';
import '../../photos/domain/photos.dart';
import '../../voice/domain/voice.dart';
import 'groups_repository.dart';

/// What one side of a group's chat shows in the list of chats.
class GroupChatSide {
  const GroupChatSide({
    this.lastText,
    this.lastAt,
    this.lastName,
    this.lastMine = false,
    this.lastVoice = false,
    this.unread = 0,
  });

  /// Null until someone has written since the reader joined.
  final String? lastText;

  /// To the minute on the anonymous side.
  final DateTime? lastAt;

  /// A display name, or the alias of that day.
  final String? lastName;
  final bool lastMine;
  final bool lastVoice;
  final int unread;
}

/// A group the reader is in. It always has both sides.
class GroupChat {
  const GroupChat({
    required this.id,
    required this.name,
    required this.restricted,
    required this.members,
    required this.muted,
    required this.official,
    required this.anonymous,
  });
  final String id;
  final String name;
  final bool restricted;
  final int members;
  final bool muted;
  final GroupChatSide official;
  final GroupChatSide anonymous;

  GroupChatSide side(GroupSpace space) =>
      space == GroupSpace.official ? official : anonymous;
  int get unread => official.unread + anonymous.unread;

  /// The side with the latest message.
  GroupSpace get latest => switch ((official.lastAt, anonymous.lastAt)) {
    (null, final _?) => GroupSpace.anonymous,
    (final a?, final b?) when b.isAfter(a) => GroupSpace.anonymous,
    _ => GroupSpace.official,
  };
}

class GroupMessage {
  const GroupMessage({
    required this.content,
    required this.sentAt,
    required this.mine,
    this.author,
    this.alias,
    this.replyTo,
    this.photos = const [],
    this.voice,
  });
  final UserContent content;

  /// To the minute on the anonymous side.
  final DateTime sentAt;
  final bool mine;

  /// On the official side only.
  final Person? author;

  /// On the anonymous side only: the writer's name on that day.
  final String? alias;
  final String? replyTo;
  final List<Photo> photos;

  /// On the official side only: a voice is recognised.
  final VoiceNote? voice;

  String get id => content.ref.id;
}

typedef GroupSide = (String group, GroupSpace space);

/// Counts of what happened on one side. Never what, who or when.
typedef GroupSignal = ({int changes, int removals});

/// The server decides who may read and write. It never gives the account behind
/// an anonymous message, not even to those who look after the group.
abstract interface class GroupChatsRepository {
  static const pageSize = 50;

  /// Every side of every group the reader is in, again after each change.
  Stream<Map<GroupSide, GroupSignal>> watchSignals();

  Future<List<GroupChat>> chats();

  /// In the order to show them: the latest [pageSize], as many [before] a
  /// message, or those [after] one. Fails as "gone" when that message is.
  Future<List<GroupMessage>> messages(
    String group,
    GroupSpace space, {
    String? before,
    String? after,
  });
  Future<void> send(
    String group,
    GroupSpace space,
    String text, {
    List<String> photos = const [],
    String? voice,
    String? replyTo,
  });

  /// The chat was open in front of the reader, down to this message. Nobody is
  /// told.
  Future<void> markRead(String messageId);
  Future<void> mute(String group, {required bool muted});

  /// Whether the reader has never written anonymously in a group chat, and so
  /// has to be told first what that does not hide.
  Future<bool> newToAnonymous();
}
