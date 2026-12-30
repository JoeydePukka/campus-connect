import '../../../shared/models/content.dart';
import '../../../shared/models/person.dart';
import '../../anonymous/domain/anonymous_repository.dart';
import '../../photos/domain/photos.dart';
import '../../voice/domain/voice.dart';

enum AliasChatStatus { incoming, outgoing, open, ended }

enum CloseFriendState {
  none('none'),
  askedByMe('asked_by_me'),
  askedByThem('asked_by_them'),
  friends('friends');

  const CloseFriendState(this.wireName);
  final String wireName;
}

/// A private chat between two aliases of one anonymous discussion.
///
/// [friend] is the only field that can identify the other student. The server
/// sends it only after both have asked to be close friends.
class AliasChat {
  const AliasChat({
    required this.id,
    required this.status,
    required this.aliasNumber,
    required this.myAliasNumber,
    required this.threadId,
    required this.threadStart,
    this.threadDeleted = false,
    this.close = CloseFriendState.none,
    this.friend,
  });

  final String id;
  final AliasChatStatus status;
  final int aliasNumber;
  final int myAliasNumber;
  final String threadId;

  /// Beginning of the discussion, as a reminder of where the two met.
  /// Empty when it began with only a photo, or was deleted.
  final String threadStart;
  final bool threadDeleted;
  final CloseFriendState close;
  final Person? friend;

  String get alias => aliasName(aliasNumber);
  String get myAlias => aliasName(myAliasNumber);
}

class AliasMessage {
  const AliasMessage({
    required this.id,
    required this.mine,
    required this.content,
    required this.sentAt,
    this.replyTo,
    this.photos = const [],
    this.voice,
  });

  final String id;
  final bool mine;
  final UserContent content;
  final DateTime sentAt;
  final String? replyTo;
  final List<Photo> photos;

  /// Instead of words and photos.
  final VoiceNote? voice;
}

/// Methods throw a permission failure when the action is not allowed. A request
/// that was declined, or that a block stopped, simply stays unanswered: anything
/// else would hint at who is behind the alias.
abstract interface class AliasChatsRepository {
  Future<List<AliasChat>> fetchChats();

  /// Repeating a request is harmless. If the other alias already asked, the
  /// chat opens.
  Future<void> requestChat(String threadId, int aliasNumber);
  Future<void> answerRequest(String chatId, {required bool accept});
  Future<void> cancelRequest(String chatId);

  Future<List<AliasMessage>> fetchMessages(String chatId);
  Future<void> sendMessage(
    String chatId,
    String body, {
    String? replyTo,
    List<String> photos = const [],
    String? voice,
  });

  /// For good: neither can start another chat from the same discussion.
  Future<void> endChat(String chatId);

  /// Asks, or agrees when the other alias has asked. Names appear once both have.
  Future<void> askCloseFriend(String chatId);

  /// The student who asked is not told.
  Future<void> dismissCloseFriend(String chatId);
}
