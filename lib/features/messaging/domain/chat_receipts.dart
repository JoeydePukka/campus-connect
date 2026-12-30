import 'chat_theme.dart';

/// How far one of the reader's own messages has come.
enum MessageStatus { sent, delivered, read }

/// What the list shows about an open chat, named or alias, and how far the
/// other student has come. Carries nothing about who they are.
class ChatSummary {
  const ChatSummary({
    required this.chatId,
    this.lastText,
    this.lastAt,
    this.lastMine = false,
    this.lastVoice = false,
    this.unread = 0,
    this.toConfirm,
    this.otherDeliveredUntil,
    this.otherReadUntil,
    this.otherTyping,
    this.theme = ChatTheme.campus,
  });

  final String chatId;

  /// Null until someone has written.
  final String? lastText;
  final DateTime? lastAt;
  final bool lastMine;

  /// The last message is a voice message, without words.
  final bool lastVoice;
  final int unread;

  /// The newest message to report as delivered. Always null for alias chats:
  /// see [otherDeliveredUntil].
  final String? toConfirm;

  /// Always null for alias chats. An app confirms all its chats at once, so two
  /// aliases changing together would show that they are one student.
  final DateTime? otherDeliveredUntil;
  final DateTime? otherReadUntil;

  /// When the other student last said that they are typing, by the server's
  /// clock. Only a change means anything: see `typingProvider`.
  final DateTime? otherTyping;

  /// How the reader wants this chat to look. The other student is not told.
  final ChatTheme theme;

  /// For a message of the reader's own.
  MessageStatus statusOf(DateTime sentAt) {
    bool reached(DateTime? until) => until != null && !sentAt.isAfter(until);
    return reached(otherReadUntil)
        ? MessageStatus.read
        : reached(otherDeliveredUntil)
        ? MessageStatus.delivered
        : MessageStatus.sent;
  }
}

/// Calls for a chat that has ended, or that a block stopped, do nothing and do
/// not say so.
abstract interface class ChatReceiptsRepository {
  /// Every open chat, again after each change.
  Stream<List<ChatSummary>> watchChats();

  /// This device has these messages. Showing a phone notification is not enough.
  Future<void> confirmDelivery(List<String> messageIds);

  /// The chat was open in front of the reader, down to this message.
  Future<void> markRead(String messageId);

  /// The reader is writing in this chat, or has stopped. Never what.
  Future<void> setTyping(String chatId, {required bool typing});

  /// Kept with the reader's account, for all their devices.
  Future<void> setTheme(String chatId, ChatTheme theme);
}
