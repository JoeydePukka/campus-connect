import '../../../shared/models/content.dart';
import '../../../shared/models/person.dart';

enum ConversationStatus { pending, accepted }

class Conversation {
  const Conversation({
    required this.id,
    required this.other,
    required this.status,
    required this.requestedByMe,
  });

  final String id;
  final Person other;
  final ConversationStatus status;
  final bool requestedByMe;
}

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.senderId,
    required this.content,
    required this.sentAt,
    this.replyTo,
  });

  final String id;
  final String senderId;
  final UserContent content;
  final DateTime sentAt;

  /// The message this one answers.
  final String? replyTo;
}

abstract interface class MessagingRepository {
  Future<List<Conversation>> fetchConversations();

  /// Returns the existing conversation if there already is one.
  Future<String> requestConversation(String userId);
  Future<void> acceptConversation(String conversationId);

  /// The latest messages, in no particular order.
  Stream<List<ChatMessage>> watchMessages(String conversationId);
  Future<void> sendMessage(
    String conversationId,
    String body, {
    String? replyTo,
  });
}
